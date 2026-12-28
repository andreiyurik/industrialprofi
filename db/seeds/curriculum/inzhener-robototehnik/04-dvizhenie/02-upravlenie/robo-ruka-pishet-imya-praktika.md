---
title: "Рука пишет твоё слово: практика"
position: 3
kind: practice
difficulty: beginner
resources:
  - title: "MuJoCo — XML Reference: actuator/position"
    url: "https://mujoco.readthedocs.io/en/stable/XMLreference.html#actuator-position"
    kind: doc
    required: false
    language: en
    note: "Что значат kp, kv и forcerange у привода положения: эти числа ты будешь менять."
  - title: "Matplotlib — Animations using Matplotlib"
    url: "https://matplotlib.org/stable/users/explain/animations/animations.html"
    kind: doc
    required: false
    language: en
    note: "Разделы FuncAnimation и Saving animations: как устроен ролик из шага 7."
---
Двухзвенная рука в MuJoCo пишет слово твоими точками: обратная кинематика, рисунок в PNG и ошибка в миллиметрах от скорости.
---
За 19 секунд рука выводит «МИР» так ровно, что отклонение меньше миллиметра. Дай ей сделать то же за 2 секунды — и у «Р» пропадают углы, а перо уходит в сторону почти на сантиметр. Расчёт углов при этом не изменился ни на цифру.

В этой практике соберётся вся глава: [точки и координаты](/ru/lessons/robo-sistemy-koordinat), [обратная кинематика](/ru/lessons/robo-kinematika), [регулятор в суставе](/ru/lessons/robo-pid-odnogo-sustava-praktika) и [движение по прямой](/ru/lessons/robo-traektoriya). А в конце рука напишет то, что придумаешь ты.

![Два рисунка слова МИР поверх серого образца: при 3 см в секунду синяя линия повторяет буквы, при 30 см в секунду углы скруглены и буквы оплыли](/lesson-images/robo-ruka-bukvy.webp)
*Одна и та же программа, разная скорость пера. Кадр из расчёта в MuJoCo.*

## Задание

**Цель.** Заставить руку написать твою букву или слово, измерить, как скорость портит форму, и вернуть качество двумя способами.

**Понадобится:** Python 3.10 или новее и `pip install mujoco numpy matplotlib pillow`. Рука лежит горизонтально, как над столом, перо — точка на конце второго звена. Трения о бумагу в модели нет.

**Шаги:**
1. Создай `hand.py`. Внутри строки `XML` — вся рука: два звена по 15 см, два сустава и два привода положения. `WORD` — буквы, каждая одной линией, точки (x; y) в сантиметрах от плеча.

```python
import mujoco
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

L1 = L2 = 0.15

XML = """
<mujoco>
  <option timestep="0.002" integrator="implicitfast"/>
  <worldbody>
    <body>
      <joint name="shoulder" axis="0 0 1" damping="0.05"/>
      <geom type="capsule" fromto="0 0 0 0.15 0 0" size="0.012" mass="0.3"/>
      <body pos="0.15 0 0">
        <joint name="elbow" axis="0 0 1" damping="0.05"/>
        <geom type="capsule" fromto="0 0 0 0.15 0 0" size="0.01" mass="0.2"/>
        <site name="pen" pos="0.15 0 0"/>
      </body>
    </body>
  </worldbody>
  <actuator>
    <position joint="shoulder" kp="4" kv="0.3" forcerange="-1 1"/>
    <position joint="elbow" kp="2" kv="0.12" forcerange="-0.6 0.6"/>
  </actuator>
</mujoco>
"""

WORD = [
    [(-10, 15), (-10, 21), (-7.5, 17.5), (-5, 21), (-5, 15)],
    [(-2, 21), (-2, 15), (3, 21), (3, 15)],
    [(6, 15), (6, 21), (9, 21), (10, 19.5), (9, 18), (6, 18)],
]


def angles(x, y):
    c = (x**2 + y**2 - L1**2 - L2**2) / (2 * L1 * L2)
    q2 = np.arccos(c)
    q1 = np.arctan2(y, x) - np.arctan2(L2 * np.sin(q2), L1 + L2 * np.cos(q2))
    return np.array([q1, q2])


def path(points, speed, dt):
    for a, b in zip(points[:-1], points[1:]):
        steps = int(np.linalg.norm(b - a) / speed / dt)
        for i in range(1, steps + 1):
            yield a + (b - a) * i / steps


def distance_to_letter(p, points):
    best = np.inf
    for a, b in zip(points[:-1], points[1:]):
        s = np.clip((p - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        best = min(best, np.linalg.norm(p - a - s * (b - a)))
    return best


def move(model, data, target):
    data.ctrl[:] = angles(*target)
    mujoco.mj_step(model, data)
    return data.site("pen").xpos[:2].copy()


def write(word, speed, pause=0):
    model = mujoco.MjModel.from_xml_string(XML)
    data = mujoco.MjData(model)
    dt = model.opt.timestep
    letters = [np.array(points) / 100 for points in word]
    data.qpos[:] = angles(*letters[0][0])
    mujoco.mj_forward(model, data)
    traces, errors, drawing_time = [], [], 0
    for letter in letters:
        start = data.site("pen").xpos[:2].copy()
        for target in path([start, letter[0]], 0.05, dt):
            move(model, data, target)
        for _ in range(250):
            move(model, data, letter[0])
        trace = []
        for a, b in zip(letter[:-1], letter[1:]):
            trace += [move(model, data, t) for t in path([a, b], speed / 100, dt)]
            trace += [move(model, data, b) for _ in range(int(pause / dt))]
        drawing_time += len(trace) * dt
        trace += [move(model, data, letter[-1]) for _ in range(250)]
        errors += [distance_to_letter(p, letter) for p in trace]
        traces.append(np.array(trace))
    return traces, np.array(errors) * 1000, drawing_time


fig, axes = plt.subplots(2, 1, figsize=(8, 7))
for ax, speed in zip(axes, [3, 30]):
    traces, errors, seconds = write(WORD, speed)
    title = f"{speed} см/с: {seconds:.1f} с, ошибка средняя {errors.mean():.1f} мм, наибольшая {errors.max():.1f} мм"
    print(title)
    for letter, trace in zip(WORD, traces):
        ax.plot(*zip(*letter), color="#bbbbbb", linewidth=5)
        ax.plot(*(trace.T * 100), color="#257de0", linewidth=2)
    ax.set_title(title, fontsize=10)
    ax.set_aspect("equal")
plt.tight_layout()
plt.savefig("word.png", dpi=150)
```

2. Запусти `python hand.py` и открой `word.png`. Серое — что просили, синее — что получилось. Расчёт занимает меньше минуты.

```text
3 см/с: 18.7 с, ошибка средняя 0.1 мм, наибольшая 0.8 мм
30 см/с: 1.9 с, ошибка средняя 1.6 мм, наибольшая 9.5 мм
```

Ошибка здесь — расстояние от пера до ближайшей точки буквы.

3. **Напиши своё.** Замени `WORD`. Начни с одной буквы: «Л», «Г», «П», «С», «З» пишутся без отрыва, список для одной буквы выглядит как `WORD = [[(0, 15), (3, 21), (6, 15)]]`. Нарисуй её на клетчатой бумаге и спиши точки по порядку обхода. Держи x от −12 до 12, y от 10 до 24: рука длиной 30 см дальше не достанет. Две одинаковые точки подряд не ставь. Между буквами программа переносит перо и след не пишет.
4. До запуска угадай ошибку на скорости 10 см/с. Замени `[3, 30]` на `[3, 10]` и проверь себя.
5. **Почини быстрое письмо паузой.** Верни `[3, 30]` и вызови `write(WORD, speed, pause=0.2)`: перо замрёт на 0,2 с в каждой точке.
6. **Разберись, почему рука отстаёт.** Убери паузу. В `XML` замени у приводов `kv="0.3"` и `kv="0.12"` на вдвое меньшие, затем на вдвое большие. `kv` — это торможение сустава по скорости.
7. **Сними ролик.** Верни прежние `kv`, добавь в конец файла и запусти:

```python
from matplotlib.animation import FuncAnimation, PillowWriter

traces, _, _ = write(WORD, 8)
fig, ax = plt.subplots(figsize=(8, 3))
ax.set_aspect("equal")
ax.set_xlim(-11.5, 11.5)
ax.set_ylim(14, 22)
ax.axis("off")
lines = [ax.plot([], [], color="#257de0", linewidth=3)[0] for _ in traces]
pen, = ax.plot([], [], "ko")
frames = [(n, i) for n, trace in enumerate(traces) for i in range(1, len(trace), 40)]


def draw(frame):
    n, i = frame
    for line, trace in zip(lines[:n + 1], traces):
        end = i if line is lines[n] else len(trace)
        line.set_data(*(trace[:end].T * 100))
    pen.set_data(*(traces[n][i:i + 1].T * 100))


FuncAnimation(fig, draw, frames).save("word.gif", writer=PillowWriter(fps=15))
```

В `word.gif` чёрная точка выводит слово у тебя на глазах. Если слово вышло за края кадра, поправь `set_xlim` и `set_ylim`.

**Что сдать.** Записью в журнал: твоё слово и список точек одной буквы, ошибки и время на 3, 10 и 30 см/с, результат паузы и `kv`, одна фраза о том, какой режим ты выбрал бы и почему.

**Самопроверка.**
- Медленная надпись читается и повторяет образец с ошибкой около миллиметра?
- Ошибка растёт вместе со скоростью?
- Ты можешь объяснить, почему пауза помогает именно в углах?

### Ответы

Для «МИР» на 10 см/с наибольшая ошибка 2,7 мм при времени 5,6 с. С паузой 0,2 с на 30 см/с она падает с 9,5 до 2,5 мм, а время растёт с 1,9 до 4,3 с: это почти вчетверо точнее, чем без паузы, и всё ещё быстрее, чем на 10 см/с с такой же ошибкой.

При `kv` вдвое меньше ошибка на 30 см/с становится 6,1 мм, вдвое больше — 14,2 мм. Привод с такими настройками отстаёт от цели примерно на время `kv / kp`, у нас 0,3 / 4 = 0,075 с. На 30 см/с перо позади цели больше чем на 2 см. На прямой это незаметно, а в углу цель уже свернула, и перо срезает поворот. Пауза даёт ему доехать.

Ноль торможения не выход: без него сустав начнёт качаться, как звено с одной П. А настоящий дешёвый сервопривод добавит люфт и дрожь, которых здесь нет.

Промышленные роботы делают тот же выбор в каждой точке программы: остановиться точно или пройти мимо плавно и быстро. Ты теперь знаешь цену обоих в миллиметрах и секундах. Следующая глава даст тебе [настоящую открытую руку](/ru/lessons/robo-so-101).
