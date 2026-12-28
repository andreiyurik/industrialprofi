---
title: "Взять кубик и перенести: практика"
position: 2
kind: practice
difficulty: intermediate
resources:
  - title: "MuJoCo Menagerie — модель robotstudio_so101"
    url: "https://github.com/google-deepmind/mujoco_menagerie/tree/main/robotstudio_so101"
    kind: software
    required: true
    language: en
    note: "Сама модель руки и сцена с кубиком. README перечисляет отличия от исходных чертежей. Apache 2.0."
  - title: "Russ Tedrake — Robotic Manipulation, глава Basic Pick and Place"
    url: "https://manipulation.csail.mit.edu/pick.html"
    kind: course
    required: false
    language: en
    note: "Конспект курса MIT: якобиан и обратная кинематика по скоростям, та же идея с выводом."
  - title: "MuJoCo — API functions"
    url: "https://mujoco.readthedocs.io/en/stable/APIreference/APIfunctions.html"
    kind: doc
    required: false
    language: en
    note: "Найди mj_jacSite: что именно возвращают две матрицы."
---
Рука SO-101 в MuJoCo берёт кубик и переносит его: обратная кинематика через якобиан, захват по трению и проверка по координатам.
---
Ты знаешь, где лежит кубик: x = 22 см, y = 5 см. А приводы принимают только углы. Чтобы рука взяла кубик, нужно найти пять углов по одной точке. В этой практике компьютер найдёт их за доли секунды, а ты увидишь, какие просьбы он выполнить не может.

![Четыре кадра: жёлтая рука раскрытым захватом подходит к зелёному кубику, сжимает его, несёт над полом и отходит от поставленного на новое место](/lesson-images/robo-so101-pick-place.webp)
*Подход, захват, перенос, отход. Кадры сняты в MuJoCo, модель robotstudio_so101 из MuJoCo Menagerie, Apache 2.0.*

## Как найти углы по точке

**Якобиан** — таблица, которая говорит, куда сдвинется захват, если чуть повернуть каждый сустав. Её считает функция `mj_jacSite` для точки `gripperframe` между губками. Зная таблицу, решаем наоборот: какой поворот суставов уменьшит промах. Делаем маленький шаг и повторяем.

Возле вытянутой руки обычное обращение таблицы требует огромных поворотов. Поэтому в расчёт добавляют малую поправку `1e-5`, которая сдерживает шаг. Этот способ называют **затухающими наименьшими квадратами**. Саму задачу «углы ↔ точка» на двух звеньях разбирает статья о [кинематике](/ru/lessons/robo-kinematika).

Кроме точки нужен наклон: захват смотрит вниз, губки сходятся вдоль оси y. Это записано матрицей `TOOL_DOWN`, её столбцы — желаемые направления трёх осей захвата.

## Задание

**Цель.** Перенести кубик из точки (22; 5) см в точку (20; −10) см и доказать это его координатами.

**Понадобится:**
- компьютер с Python 3.10 или новее, видеокарта не нужна;
- программа `git`;
- около часа.

**Шаги:**
1. Скачай из MuJoCo Menagerie только папку с этой рукой, без остальных роботов:

```bash
git clone --depth 1 --filter=blob:none --sparse https://github.com/google-deepmind/mujoco_menagerie.git
cd mujoco_menagerie
git sparse-checkout set robotstudio_so101
cd robotstudio_so101
pip install mujoco numpy
```

2. Открой сцену и подвигай суставы ползунками на вкладке Control справа:

```bash
python -m mujoco.viewer --mjcf=scene_box.xml
```

Кубик лежит в 50 см от основания. Рука у пола дотягивается не дальше 43 см от оси поворота, поэтому скрипт сам переставит кубик поближе, записав его координаты в `data.qpos`. Со столом настоящей руки ты сделал бы то же самое пальцами.

3. Создай в этой папке файл `pick.py`:

```python
import mujoco
import numpy as np

model = mujoco.MjModel.from_xml_path("scene_box.xml")
data = mujoco.MjData(model)
plan = mujoco.MjData(model)

ARM = 5
site = model.site("gripperframe").id
low, high = model.jnt_range[:ARM].T

START = np.array([0.22, 0.05])
GOAL = np.array([0.20, -0.10])
OPEN, CLOSED = 1.0, -0.17
GRIP_TORQUE = 2.94
LOW, HIGH = 0.035, 0.08
TOOL_DOWN = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0]])
model.actuator_forcerange[ARM] = [-GRIP_TORQUE, GRIP_TORQUE]


def solve(point, seed):
    plan.qpos[:ARM] = seed
    jac_pos = np.zeros((3, model.nv))
    jac_rot = np.zeros((3, model.nv))
    for _ in range(200):
        mujoco.mj_forward(model, plan)
        axes = plan.site_xmat[site].reshape(3, 3)
        turn = np.cross(axes.T, TOOL_DOWN.T).sum(axis=0) / 2
        error = np.concatenate([point - plan.site_xpos[site], 0.1 * turn])
        mujoco.mj_jacSite(model, plan, jac_pos, jac_rot, site)
        jac = np.vstack([jac_pos[:, :ARM], 0.1 * jac_rot[:, :ARM]])
        step = jac.T @ np.linalg.solve(jac @ jac.T + 1e-5 * np.eye(6), error)
        plan.qpos[:ARM] = np.clip(plan.qpos[:ARM] + step, low, high)
    mujoco.mj_forward(model, plan)
    miss = np.linalg.norm(point - plan.site_xpos[site])
    return plan.qpos[:ARM].copy(), miss


def move(name, joints, grip, seconds):
    start = data.ctrl.copy()
    end = np.append(joints, grip)
    steps = round(seconds / model.opt.timestep)
    for i in range(1, steps + 1):
        share = (1 - np.cos(np.pi * i / steps)) / 2
        data.ctrl[:] = start + (end - start) * share
        mujoco.mj_step(model, data)
    x, y, z = data.body("box").xpos
    print(f"{name:<12} кубик: x={x:+.3f}  y={y:+.3f}  z={z:.3f} м")


data.qpos[ARM + 1:ARM + 4] = [*START, 0.03]
mujoco.mj_forward(model, data)
data.ctrl[ARM] = OPEN

points = {
    "above_start": [*START, HIGH],
    "grasp": [*START, LOW],
    "above_goal": [*GOAL, HIGH],
    "place": [*GOAL, LOW],
}
poses = {}
seed = model.key_qpos[0][:ARM]
for name, point in points.items():
    seed, miss = solve(point, seed)
    poses[name] = seed
    print(f"{name:<12} промах расчёта {miss * 1000:.1f} мм")

move("подход", poses["above_start"], OPEN, 1.5)
move("опускание", poses["grasp"], OPEN, 1.0)
move("захват", poses["grasp"], CLOSED, 2.5)
move("подъём", poses["above_start"], CLOSED, 1.0)
move("перенос", poses["above_goal"], CLOSED, 1.5)
move("установка", poses["place"], CLOSED, 1.0)
move("отпускание", poses["place"], OPEN, 0.8)
move("отход", poses["above_goal"], OPEN, 1.0)

miss = np.linalg.norm(data.body("box").xpos[:2] - GOAL)
print(f"от цели: {miss * 100:.1f} см")
```

`solve` считает на копии состояния `plan` и ничего не двигает. Первую догадку берёт из готового кадра `pickup`, записанного в сцене. `move` плавно меняет команды приводам и даёт физике идти. Положением кубика она не управляет: его несут только трение и губки.

4. Запусти `python pick.py`. Должно получиться:

```text
above_start  промах расчёта 0.0 мм
grasp        промах расчёта 0.0 мм
above_goal   промах расчёта 0.0 мм
place        промах расчёта 0.0 мм
подход       кубик: x=+0.220  y=+0.050  z=0.030 м
опускание    кубик: x=+0.220  y=+0.051  z=0.030 м
захват       кубик: x=+0.220  y=+0.050  z=0.031 м
подъём       кубик: x=+0.220  y=+0.051  z=0.075 м
перенос      кубик: x=+0.200  y=-0.099  z=0.075 м
установка    кубик: x=+0.201  y=-0.099  z=0.031 м
отпускание   кубик: x=+0.201  y=-0.094  z=0.030 м
отход        кубик: x=+0.201  y=-0.094  z=0.030 м
от цели: 0.6 см
```

Центр кубика поднялся с 3,0 до 7,5 см, переехал на 15 см вбок и встал в 6 мм от цели. Заметь: при отпускании он сместился на 5 мм. Губка, уходя, потянула его за собой.

5. Сломай три вещи по очереди. Перед запуском запиши прогноз.
   - `GRIP_TORQUE = 0.1` — слабый захват.
   - `HIGH = 0.11` — поднимать выше.
   - `START = np.array([0.5, 0.0])` — кубик на исходном месте.
6. Ограничь моторы, как у настоящей версии на 7,4 В: замени строку с `actuator_forcerange` на две.

```python
model.actuator_forcerange[:] = [-1.62, 1.62]
model.actuator_forcerange[ARM] = [-0.81, 0.81]
```

**Что сдать.** Записью в журнал: высоту и конечные координаты кубика, результат каждого из трёх опытов с причиной и итог шага 6.

**Самопроверка.**
- В основном запуске все четыре промаха расчёта меньше 1 мм?
- Высота кубика при переносе больше 7 см, а расстояние до цели меньше 1 см?
- Для каждой неудачи ты назвал, отказал расчёт или физика?

### Ответы

`GRIP_TORQUE = 0.1`: расчёт точен, но кубик остаётся на полу, в 15 см от цели. Подвижная губка упирается в него и прижимает к полу, а довести до второй губки силы не хватает. Это отказ физики. Как считать нужную силу, показано в статье о [захвате](/ru/lessons/robo-zahvat-predmeta).

`HIGH = 0.11`: над точками появляется промах около 3–4 см. Наклон кисти упирается в предел 1,66 рад, и на такой высоте захват нельзя держать строго вниз. Отказал расчёт: по дороге вверх кисть наклоняется, и кубик остаётся на месте.

`START` в 50 см: промах 48 см. Точка вне досягаемости, и это видно по числу ещё до движения. На настоящем роботе проверяй промах до команды приводам.

С моментами 1,62 и 0,81 Н·м кубик переносится так же: 96 г для этой руки немного.

В симуляторе координаты кубика известны точно. Настоящей руке их должна дать камера: это следующая задача, [найти кубик по цвету](/ru/lessons/robo-nayti-predmet-kameroy-praktika).
