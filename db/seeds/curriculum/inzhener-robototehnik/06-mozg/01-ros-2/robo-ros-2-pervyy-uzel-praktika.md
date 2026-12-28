---
title: "Два узла ROS 2 на Python: практика"
position: 2
kind: practice
difficulty: beginner
resources:
  - title: "ROS 2 Lyrical — Writing a simple publisher and subscriber (Python)"
    url: "https://docs.ros.org/en/lyrical/ROS-Framework/client-libraries/Working-with-Client-Libraries/Writing-A-Simple-Py-Publisher-And-Subscriber.html"
    kind: doc
    required: false
    language: en
    note: "Те же два узла, но оформленные пакетом: следующий шаг после этой практики."
  - title: "ROS 2 Lyrical — Learning about topics"
    url: "https://docs.ros.org/en/lyrical/ROS-Framework/interfaces/topics/Understanding-ROS2-Topics/Understanding-ROS2-Topics.html"
    kind: doc
    required: false
    language: en
    note: "Команды ros2 topic и граф узлов в rqt_graph."
  - title: "Docker Official Image: ros"
    url: "https://hub.docker.com/_/ros"
    kind: software
    required: true
    language: en
    note: "Образ, в котором уже стоит ROS 2. Здесь берём тег lyrical-ros-core."
---
Первая программа на ROS 2 без установки: два узла на Python в Docker, угол колена по топику и тревога при превышении.
---
Один узел сообщает угол колена 10 раз в секунду, второй предупреждает, когда колено согнуто сильнее предела. Всё вместе занимает два коротких файла. А в конце ты увидишь неприятную вещь: если первый узел умрёт, сторож будет спокойно молчать.

Берём выпуск ROS 2 Lyrical Luth: он с долгой поддержкой, до мая 2031 года. Ставить его в свою систему не нужно: всё лежит в контейнере Docker, изолированной среде, которую легко удалить. Зачем вообще нужны узлы и топики, разобрано в [статье о ROS 2](/ru/lessons/robo-ros-2).

## Задание

**Цель.** Запустить два узла, подслушать их топик и научить сторожа замечать молчание.

**Понадобится:**
- компьютер с Docker: Docker Desktop в Windows и macOS или Docker Engine в Linux;
- около 1 ГБ на диске (скачивается примерно 230 МБ);
- три окна терминала.

**Шаги:**
1. Создай папку `ros-knee` и в ней файл `knee.py`. Угол здесь выдуманный: он плавно ходит от 0,2 до 1,8 рад. В ROS углы принято передавать в радианах.

```python
import math

import rclpy
from rclpy.executors import ExternalShutdownException
from rclpy.node import Node
from std_msgs.msg import Float64


class Knee(Node):
    def __init__(self):
        super().__init__("knee")
        self.publisher = self.create_publisher(Float64, "knee_angle", 10)
        self.time = 0.0
        self.create_timer(0.1, self.send)

    def send(self):
        self.time += 0.1
        self.publisher.publish(Float64(data=1.0 + 0.8 * math.sin(self.time)))


try:
    with rclpy.init():
        rclpy.spin(Knee())
except (KeyboardInterrupt, ExternalShutdownException):
    pass
```

2. Рядом создай `guard.py`:

```python
import rclpy
from rclpy.executors import ExternalShutdownException
from rclpy.node import Node
from std_msgs.msg import Float64

LIMIT = 1.6


class Guard(Node):
    def __init__(self):
        super().__init__("guard")
        self.create_subscription(Float64, "knee_angle", self.check, 10)

    def check(self, message):
        if message.data > LIMIT:
            self.get_logger().warning(f"колено {message.data:.2f} рад, предел {LIMIT}")


try:
    with rclpy.init():
        rclpy.spin(Guard())
except (KeyboardInterrupt, ExternalShutdownException):
    pass
```

`rclpy` — библиотека ROS 2 для Python. `spin` ждёт событий и вызывает твои функции: по таймеру или по приходу сообщения. Число 10 — длина очереди сообщений.

3. **Первое окно.** Из папки `ros-knee` запусти контейнер и в нём первый узел. Папка будет видна внутри как `/work`, сборка пакета не нужна.

```bash
docker run -it --rm --name robo-ros -v "${PWD}:/work" -w /work ros:lyrical-ros-core bash
python3 knee.py
```

Вторая строка выполняется уже внутри контейнера. Узел молчит: он только публикует. Если Linux отвечает `permission denied`, добавь `sudo` перед `docker`.

4. **Второе окно.** Зайди в тот же контейнер и запусти сторожа:

```bash
docker exec -it robo-ros /ros_entrypoint.sh bash
python3 guard.py
```

Появятся серии предупреждений, между сериями паузы:

```
[WARN] [1798452288.260703215] [guard]: колено 1.63 рад, предел 1.6
[WARN] [1798452288.328639564] [guard]: колено 1.67 рад, предел 1.6
```

5. **Третье окно.** Зайди так же (`docker exec`) и посмотри на систему снаружи:

```bash
ros2 node list
ros2 topic list
ros2 topic echo --once /knee_angle
ros2 topic hz /knee_angle
```

Вывод с нашего запуска (`hz` останови через Ctrl+C):

```
/guard
/knee

/knee_angle
/parameter_events
/rosout

data: 1.6542130036210585
---

WARNING: topic [/knee_angle] does not appear to be published yet
average rate: 9.983
	min: 0.099s max: 0.103s std dev: 0.00143s window: 9
```

Предупреждение в начале `hz` появляется, пока команда ещё ищет издателя. Дальше видно частоту: почти ровно 10 Гц, паузы от 99 до 103 мс. Два других топика ROS 2 создаёт сам.

6. В первом окне нажми Ctrl+C. Сторож замолчит. Молчит он так же, как при исправном колене ниже предела.
7. Научи его замечать тишину. Останови `guard.py`, замени в нём весь класс `Guard` на этот и запусти снова вместе с `knee.py`:

```python
class Guard(Node):
    def __init__(self):
        super().__init__("guard")
        self.create_subscription(Float64, "knee_angle", self.check, 10)
        self.last = self.get_clock().now()
        self.create_timer(0.5, self.watch)

    def watch(self):
        silence = (self.get_clock().now() - self.last).nanoseconds / 1e9
        if silence > 0.5:
            self.get_logger().error(f"нет угла {silence:.1f} с")

    def check(self, message):
        self.last = self.get_clock().now()
        if message.data > LIMIT:
            self.get_logger().warning(f"колено {message.data:.2f} рад, предел {LIMIT}")
```

8. Снова останови `knee.py`. Теперь сторож каждые полсекунды пишет `[ERROR] ... нет угла`, и число секунд растёт. Несколько таких строк возможны и сразу после запуска: узлы ещё не нашли друг друга.
9. Пока `knee.py` остановлен, подставь угол руками из третьего окна:

```bash
ros2 topic pub --once /knee_angle std_msgs/msg/Float64 "{data: 2.5}"
```

Сторож сообщит о 2,50 рад. Он не знает, кто прислал число: настоящий датчик или ты с клавиатуры. Всё, что подключено к той же сети и тому же домену ROS, по умолчанию может публиковать в твои топики.

10. Убери за собой. Введи `exit` во всех окнах: контейнер удалится сам. Если образ больше не нужен: `docker rmi ros:lyrical-ros-core`.

**Что сдать.** Записью в журнал: частота из `ros2 topic hz`, первая строка с ошибкой после остановки узла и ответ, почему сторож из шага 2 не годится для защиты.

**Самопроверка.**
- Частота близка к 10 Гц?
- Сторож сообщает и о большом угле, и о пропавших данных?
- Ты можешь сказать, что изменить в `knee.py`, чтобы частота стала 50 Гц, и проверить это командой?

### Ответы

Первый сторож реагирует только на пришедшие сообщения, поэтому смерть датчика для него выглядит как порядок. Для 50 Гц замени в таймере `0.1` на `0.02` и так же прибавку к `self.time`, иначе колено начнёт качаться в пять раз быстрее. Даже второй сторож только пишет в журнал и моторы не останавливает: защита людей требует отдельного [аварийного стопа](/ru/lessons/robo-bezopasnost-robota).

Следующая часть главы о том, как узел получает данные о мире: [как пиксель камеры становится направлением](/ru/lessons/robo-kamera-i-glubina).
