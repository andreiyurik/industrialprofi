---
title: "Найти спрятанную поломку: практика"
position: 2
kind: practice
difficulty: intermediate
resources:
  - title: "Matplotlib — Quick start guide"
    url: "https://matplotlib.org/stable/users/explain/quick_start.html"
    kind: doc
    required: false
    language: en
    note: "Фигура, оси и подписи: хватит, чтобы переделать графики под свой вопрос."
  - title: "MuJoCo — Python bindings"
    url: "https://mujoco.readthedocs.io/en/stable/python.html"
    kind: doc
    required: false
    language: en
    note: "Как читать и менять модель из Python, например трение в суставе."
---
Практика диагностики: в симуляторе суставу спрятана одна из трёх поломок. Запиши журнал, построй графики и докажи причину.
---
В суставе одна поломка из трёх: сбился ноль энкодера, выросло трение или батарея не держит нагрузку. Какая, решает номер случая, и по коду её не угадать, пока не запустишь. У тебя есть журнал и исправный сустав для сравнения.

Способ разобран в статье о [диагностике по журналу](/ru/lessons/robo-zhurnal-i-diagnostika). Здесь его нужно применить и защитить вывод числами.

## Задание

**Цель.** Назвать поломку и опровергнуть две другие по данным.

**Понадобится:**
- Python 3.10 или новее, видеокарта не нужна;
- около сорока минут.

**Шаги:**
1. Установи библиотеки: `pip install mujoco numpy matplotlib`.
2. Создай `fault.py`. Это одно звено 30 см с грузом 0,5 кг на конце. Оно поднимается и опускается по заданной программе восемь секунд.

```python
import csv
import random
import sys

import mujoco
import numpy as np

ARM = """
<mujoco>
  <option timestep="0.002" integrator="implicitfast"/>
  <worldbody>
    <body>
      <joint name="elbow" axis="0 -1 0" damping="0.05"/>
      <geom type="capsule" fromto="0 0 0 0.3 0 0" size="0.015" mass="0.5"/>
      <geom type="sphere" pos="0.3 0 0" size="0.03" mass="0.5"/>
    </body>
  </worldbody>
  <actuator><motor joint="elbow"/></actuator>
</mujoco>
"""
GRAVITY = 0.5 * 9.81 * 0.15 + 0.5 * 9.81 * 0.3
KP, KD = 30, 2
SUPPLY, WINDING = 12.0, 3.0
GOALS = [0.0, 1.0, 0.3, 1.2, 0.0]

case = int(sys.argv[1]) if len(sys.argv) > 1 else 0
dice = random.Random(case)
fault = dice.choice(["encoder", "friction", "power"]) if case else "none"
offset = dice.choice([-1, 1]) * dice.uniform(0.08, 0.15) if fault == "encoder" else 0.0
friction = dice.uniform(0.6, 0.9) if fault == "friction" else 0.05
battery = dice.uniform(1.6, 2.0) if fault == "power" else 0.1

model = mujoco.MjModel.from_xml_string(ARM)
model.dof_frictionloss[0] = friction
data = mujoco.MjData(model)


def target_at(time):
    step = min(int(time // 2), len(GOALS) - 2)
    share = min((time - 2 * step) / 0.8, 1.0)
    share = (1 - np.cos(np.pi * share)) / 2
    return GOALS[step] + (GOALS[step + 1] - GOALS[step]) * share


rows = []
while data.time < 8:
    target = target_at(data.time)
    encoder = data.qpos[0] + offset
    speed = data.qvel[0]
    command = GRAVITY * np.cos(encoder) + KP * (target - encoder) - KD * speed
    ceiling = (SUPPLY - abs(speed)) / (WINDING + battery)
    torque = np.clip(command, -ceiling, ceiling)
    data.ctrl[0] = torque
    if len(rows) * 0.02 <= data.time:
        rows.append([
            round(data.time, 2),
            round(target, 4),
            round(encoder, 4),
            round(data.qpos[0] + dice.gauss(0, 0.005), 4),
            round(command, 3),
            round(abs(torque) + dice.gauss(0, 0.02), 3),
            round(SUPPLY - battery * abs(torque) + dice.gauss(0, 0.03), 2),
        ])
    mujoco.mj_step(model, data)

with open(f"log{case}.csv", "w", newline="") as file:
    writer = csv.writer(file)
    writer.writerow(["time", "target", "encoder", "imu", "command", "current", "voltage"])
    writer.writerows(rows)

print(f"записано строк: {len(rows)}, файл log{case}.csv")
if "answer" in sys.argv:
    print("поломка:", fault, f"сдвиг {offset:+.3f} рад, трение {friction:.2f} Н·м, батарея {battery:.2f} Ом")
```

В журнале семь колонок: время, цель, энкодер, угол по IMU (независимый, с шумом около 0,3°), запрошенный момент, ток и напряжение.

3. Создай `plot.py`:

```python
import sys

import matplotlib.pyplot as plt
import numpy as np

case = sys.argv[1]
good = np.genfromtxt("log0.csv", delimiter=",", names=True)
bad = np.genfromtxt(f"log{case}.csv", delimiter=",", names=True)

panels = {
    "angle, rad": lambda log: log["encoder"],
    "encoder - imu, rad": lambda log: log["encoder"] - log["imu"],
    "current, A": lambda log: log["current"],
    "voltage, V": lambda log: log["voltage"],
}
figure, axes = plt.subplots(len(panels), sharex=True, figsize=(9, 9))
for axis, (title, value) in zip(axes, panels.items()):
    axis.plot(good["time"], value(good), color="gray", label="healthy")
    axis.plot(bad["time"], value(bad), color="red", label=f"case {case}")
    axis.set_ylabel(title)
    axis.grid(True)
axes[1].set_ylim(-0.2, 0.2)
axes[3].set_ylim(0, 13)
axes[0].plot(bad["time"], bad["target"], "k--", label="target")
axes[0].legend()
axes[-1].set_xlabel("time, s")
figure.tight_layout()
figure.savefig(f"log{case}.png", dpi=120)
print(f"график в log{case}.png")
```

4. Запиши исправный журнал: `python fault.py 0`.
5. Выбери любое число от 1 до 100, например 42. Выполни `python fault.py 42`, затем `python plot.py 42`. Открой `log42.png`.
6. Запиши гипотезу. Для неё назови наблюдение, которое её опровергло бы, и проверь это по графику или по CSV.
7. Опровергни две остальные гипотезы, каждую одним числом из журнала.
8. Только теперь проверь себя: `python fault.py 42 answer`.
9. Пройди ещё случаи, пока не встретишь все три поломки. Номера бери вразброс: у соседних поломка часто одна и та же.

**Что сдать.** Записью в журнал по каждой из трёх поломок: номер случая, симптом, гипотеза, опровергающая проверка с числом, две отброшенные причины и что сделал бы на настоящем роботе.

**Самопроверка.**
- Для каждого вывода есть число из журнала, а не только «на графике видно»?
- Ты сравнивал с исправным случаем, а не с представлением о нём?
- Объясняет ли твоя причина все странности на графиках, включая ток?

### Подсказки

Открывай, если застрял.

- Смотри на разность энкодера и IMU. У исправного сустава это шум около нуля.
- Найди участки, где цель стоит на месте. Сравни там ошибку и ток после подъёма и после спуска.
- Посмотри на напряжение в неподвижной горизонтальной позе, в начале записи.

### Ответы

Сдвиг энкодера (на железе так выглядит, например, неудачная [калибровка](/ru/lessons/robo-kalibrovka)): разность энкодера и IMU постоянна, от 4,5 до 8,5° в ту или другую сторону, напряжение в норме. График угла по энкодеру почти не отличается от исправного, и в этом ловушка.

Трение: в покое цель минус энкодер 0,7–1° и меняет знак вслед за направлением подхода. Ток на тех же углах после подъёма выше исправного, после спуска ниже.

Просадка: напряжение в горизонтальной позе около 8 В вместо 11,8. Запрошенный момент в колонке `command` местами в разы больше тока: приводу столько взять негде. Сустав отстаёт, а при спуске может провалиться ниже цели.

Мы прогнали сто случаев: эти три признака разделили поломки без ошибок. В настоящем роботе так чисто бывает редко. Там добавляются нагрев, люфт и две причины сразу. Следующий шаг — [свой проект](/ru/lessons/robo-itogovyy-proekt-praktika), где такой разбор пригодится.
