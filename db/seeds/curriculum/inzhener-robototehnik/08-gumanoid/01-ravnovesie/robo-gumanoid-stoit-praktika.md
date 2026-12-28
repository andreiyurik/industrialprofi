---
title: "Гуманоид стоит: практика с регулятором LQR"
position: 2
kind: practice
difficulty: advanced
resources:
  - title: "MuJoCo — урок LQR (LQR.ipynb)"
    url: "https://github.com/google-deepmind/mujoco/blob/main/python/LQR.ipynb"
    kind: software
    required: true
    language: en
    note: "Официальный урок, по мотивам которого написан этот скрипт. Там тот же робот стоит на одной ноге, а веса подобраны тоньше."
  - title: "Russ Tedrake — Underactuated Robotics, Linear Quadratic Regulators"
    url: "https://underactuated.mit.edu/lqr.html"
    kind: course
    required: false
    language: en
    note: "Откуда берётся матрица K: уравнение Риккати и его смысл. Нужны матрицы и производные."
  - title: "Модель humanoid.xml"
    url: "https://github.com/google-deepmind/mujoco/blob/main/model/humanoid/humanoid.xml"
    kind: software
    required: true
    language: en
    note: "Тот же робот, что в главе 2. Здесь в нём понадобятся моторы голеностопов."
terms:
  - term: "LQR"
    full: "Linear Quadratic Regulator, линейно-квадратичный регулятор"
    note: "Считает для всех моторов сразу команду по отклонению от нужной позы, взвешивая точность против усилий."
---
LQR для гуманоида в MuJoCo: тот же робот, что падал, стоит и выдерживает толчок 100 Н. Скрипт по частям и поиск предела.
---
Робот из [второй главы](/ru/lessons/robo-derzhat-pozu-praktika) держал все суставы и всё равно лёг лицом в пол, причём без всякого толчка. Сегодня тот же `humanoid.xml`, те же 21 мотор и 20 Н·м на голеностоп, а робот стоит и выдерживает удар в спину. Изменилось одно: каждый мотор теперь знает, что делает всё тело.

В прошлый раз колено смотрело только на угол колена. Теперь команда каждому мотору складывается из всех отклонений: наклона туловища, его скорости, всех углов и их скоростей. Это таблица чисел `K` размером 21 × 54: строка на мотор, столбец на отклонение. Подбирать 1134 числа руками не придётся.

## Задание

**Цель.** Поставить гуманоида, найти самый сильный толчок, который он выдерживает, и объяснить этот предел числом.

**Понадобится:**
- папка `robot` с `humanoid.xml` из [первой практики](/ru/lessons/robo-pervyy-gumanoid-praktika) и её окружением;
- библиотеки: `pip install mujoco numpy scipy pillow`. Видеокарта не нужна, один запуск занимает несколько секунд.

**Шаги.** Создай `stand.py` и переноси в него куски по порядку.

**1. Робот и размеры задачи.** `nv` — число степеней свободы модели (27: шесть у туловища в пространстве и 21 сустав), `nu` — число моторов.

```python
import sys

import mujoco
import numpy as np
import scipy.linalg

model = mujoco.MjModel.from_xml_path("humanoid.xml")
data = mujoco.MjData(model)
nv, nu = model.nv, model.nu
```

**2. Рабочая точка.** Регулятору нужна поза, в которой робот может стоять неподвижно. Спросим симулятор наоборот: какие силы нужны, чтобы ускорение было нулевым? Это `mj_inverse`, обратная динамика. Если пол слишком высоко или низко под стопами, выйдет, что туловище кто-то должен держать за шиворот. Перебираем высоту, пока эта невозможная сила не станет наименьшей.

```python
def holding_forces(height):
    mujoco.mj_resetData(model, data)
    data.qpos[2] = height
    mujoco.mj_forward(model, data)
    data.qacc[:] = 0
    mujoco.mj_inverse(model, data)
    return data.qfrc_inverse.copy()


heights = np.linspace(1.25, 1.30, 1001)
height = min(heights, key=lambda h: abs(holding_forces(h)[2]))
forces = holding_forces(height)
pose = data.qpos.copy()
```

**3. Команды покоя.** Моменты, которые держат позу, делим на передаточное число каждого мотора и получаем команды `u0` от −1 до 1.

```python
dofs = model.jnt_dofadr[model.actuator_trnid[:, 0]]
u0 = forces[dofs] / model.actuator_gear[:, 0]
```

**4. Как малые отклонения меняют движение.** Слегка сдвигаем каждый угол, скорость и команду и смотрим, что изменится за один шаг. Получаются две матрицы: новое отклонение = `A` × старое отклонение + `B` × добавка к команде. Это приближение, и верно оно только рядом с рабочей точкой.

```python
mujoco.mj_resetData(model, data)
data.qpos[:] = pose
data.ctrl[:] = u0
A = np.zeros((2 * nv, 2 * nv))
B = np.zeros((2 * nv, nu))
mujoco.mjd_transitionFD(model, data, 1e-6, True, A, B, None, None)
```

**5. Цена ошибки.** Регулятору надо сказать, что считать плохим. `balance` показывает, насколько центр масс уезжает относительно стоп: за это штраф 1000. За отклонение каждого сустава — 1, за расход мотора — тоже 1 (матрица `R`). Положение самого туловища не штрафуется: важно стоять над стопами, а где именно — всё равно.

```python
mujoco.mj_forward(model, data)
com = np.zeros((3, nv))
left = np.zeros((3, nv))
right = np.zeros((3, nv))
mujoco.mj_jacSubtreeCom(model, data, com, 0)
mujoco.mj_jacBodyCom(model, data, left, None, model.body("foot_left").id)
mujoco.mj_jacBodyCom(model, data, right, None, model.body("foot_right").id)
balance = com - (left + right) / 2

Q = np.zeros((2 * nv, 2 * nv))
Q[:nv, :nv] = 1000 * balance.T @ balance + np.diag([0] * 6 + [1] * (nv - 6))
R = np.eye(nu)
```

**6. Матрица K.** SciPy решает уравнение Риккати, из решения получается `K`: такая таблица, при которой суммарный штраф за всё будущее наименьший. Вывод есть в курсе по ссылке, здесь он не нужен.

```python
P = scipy.linalg.solve_discrete_are(A, B, Q, R)
K = np.linalg.solve(R + B.T @ P @ B, B.T @ P @ A)
```

**7. Толчок.** Теперь всё управление занимает две строки: измерить отклонение и вычесть `K @ error` из команд покоя. `np.clip` не даёт мотору больше, чем он может. На первой секунде в туловище 0,1 с давит заданная сила. Заодно печатаем точку захвата из [прошлой статьи](/ru/lessons/robo-ravnovesie-i-tochka-zahvata) и команду левому голеностопу.

```python
push = float(sys.argv[1]) if len(sys.argv) > 1 else 100.0
axis = 1 if "side" in sys.argv else 0
torso = model.body("torso").id
moved = np.zeros(nv)
frames = []
renderer = mujoco.Renderer(model, 480, 360) if "film" in sys.argv else None
camera = mujoco.MjvCamera()
camera.lookat[:] = 0.3, 0, 0.8
camera.distance, camera.azimuth, camera.elevation = 3.2, 90, -8

mujoco.mj_resetData(model, data)
data.qpos[:] = pose
while data.time < 6:
    mujoco.mj_differentiatePos(model, moved, 1, pose, data.qpos)
    error = np.concatenate([moved, data.qvel])
    data.ctrl[:] = np.clip(u0 - K @ error, -1, 1)
    data.xfrc_applied[torso, axis] = push if 1 <= data.time < 1.1 else 0
    mujoco.mj_step(model, data)
    step = round(data.time / model.opt.timestep)
    if step % 40 == 0 and 1 <= data.time < 2.1 or step % 1000 == 0:
        mujoco.mj_subtreeVel(model, data)
        ankles = (data.body("foot_left").xpos[0] + data.body("foot_right").xpos[0]) / 2
        capture = data.subtree_com[0][0] - ankles + data.subtree_linvel[0][0] / 3.4
        ankle = data.ctrl[model.actuator("ankle_y_left").id] * 20
        print(f"{data.time:.1f} с  торс {data.body('torso').xpos[2]:.2f} м  "
              f"точка захвата {capture * 100:+5.1f} см  голеностоп {ankle:+5.1f} Н·м")
    if renderer and step in (210, 260, 320, 1200):
        renderer.update_scene(data, camera)
        frames.append(renderer.render())

fell = data.body("torso").xpos[2] < 1.0
print(f"толчок {push:.0f} Н:", "упал" if fell else "устоял")

if frames:
    from PIL import Image

    Image.fromarray(np.hstack(frames)).save("push.png")
```

**8. Запусти.** Число после имени файла — сила толчка в ньютонах.

```bash
python stand.py 0
python stand.py 100
python stand.py 150
```

Конец вывода для 100 Н:

```text
1.0 с  торс 1.28 м  точка захвата  +2.4 см  голеностоп  +4.2 Н·м
1.2 с  торс 1.28 м  точка захвата  +7.6 см  голеностоп +20.0 Н·м
1.4 с  торс 1.25 м  точка захвата  +7.0 см  голеностоп +20.0 Н·м
1.6 с  торс 1.24 м  точка захвата  +6.1 см  голеностоп +20.0 Н·м
1.8 с  торс 1.25 м  точка захвата  +4.0 см  голеностоп +20.0 Н·м
2.0 с  торс 1.27 м  точка захвата  +2.5 см  голеностоп  +6.6 Н·м
5.0 с  торс 1.28 м  точка захвата  +2.4 см  голеностоп  +4.3 Н·м
толчок 100 Н: устоял
```

Голеностоп почти секунду работает на пределе, но точка захвата остаётся ближе 10 см, и робот возвращается. При 150 Н она уже через 0,2 с стоит на 12,8 см, дальше только растёт: 17,5, 25,2, 36,5 см. Торс падает до 0,31 м.

**9. Посмотри.** `python stand.py 100 film` и `python stand.py 150 film` сохранят четыре кадра в `push.png` (на 1,05; 1,3; 1,6 и 6 секундах). Кадры обоих запусков переименуй, чтобы сравнить. На Linux без экрана перед командой добавь `MUJOCO_GL=egl`.

![Четыре кадра при толчке 100 Н: гуманоид стоит, подаётся вперёд, сгибается в тазу и снова стоит прямо](/lesson-images/robo-lqr-tolchok-100.webp)
*Толчок 100 Н: устоял. Согнулся в тазу и вернулся. Модель humanoid — Google DeepMind, Apache 2.0.*

![Четыре кадра при толчке 150 Н: гуманоид сгибается всё сильнее и в последнем кадре лежит на полу](/lesson-images/robo-lqr-tolchok-150.webp)
*Толчок 150 Н: упал. Те же моменты времени и та же модель.*

**10. Найди предел.** Подбери наибольшую силу, при которой робот устоял, с точностью 5 Н. Начни с середины между 100 и 150 и каждый раз дели промежуток пополам. Повтори для толчка назад (отрицательное число) и вбок: `python stand.py 100 side`. Для бокового толчка смотри только на слова «устоял» или «упал»: точка захвата в выводе считается вперёд.

**11. Предскажи и проверь.** В копии `humanoid.xml` найди строки `ankle_y_right` и `ankle_y_left` в блоке `actuator` и замени `gear="20"` на `gear="30"`. До запуска посчитай новый предел вперёд по формуле точки захвата. Учти, что передняя точка касания стопы в этой модели в 14 см от голеностопа. Потом замени имя файла в скрипте и проверь.

**Что сдать.** Записью в журнал: три найденных предела (вперёд, назад, вбок), твой расчёт из шага 11, результат симуляции и одной фразой, почему с тем же роботом из главы 2 всё было иначе.

**Самопроверка.**
- При 0 Н торс все 6 секунд на высоте 1,28 м?
- Предел вперёд у тебя около 110 Н, назад около 130, вбок около 120?
- Ты можешь объяснить предел через точку захвата и момент голеностопа, не говоря «регулятор слабый»?

### Ответы

Вперёд робот выдерживает около 110 Н, назад около 130, вбок около 120. У самой границы ответ рваный: назад модель падает при 131 и 132 Н, устаивает при 133 и 134 и снова падает при 135. Исход там решают мелочи в касании стоп с полом, поэтому предел и ищут с точностью 5 Н, а не до ньютона. С голеностопами по 30 Н·м момента хватает уже на 15 см, и пределом становится точка касания в 14 см: (14 − 2,6) см соответствуют импульсу около 15,8 Н·с, то есть 158 Н. Симуляция даёт около 153 Н.

## Почему это всё ещё только стойка

Стопы ни разу не оторвались от пола. `K` посчитана для одной позы: сделай робот шаг, изменятся опора и матрицы `A` и `B`, и таблица станет неверной. Шагать LQR не умеет, поэтому точка захвата за пределом стоп для него приговор.

Есть и вторая причина не радоваться раньше времени. Скрипт берёт положение и скорость туловища прямо из симулятора, без шума и задержки, а модель считает точной. Настоящему роботу это всё приходится добывать из [датчиков](/ru/lessons/robo-datchiki-enkoder-imu-sila), и [симулятор об этом молчит](/ru/lessons/robo-gde-simulyator-vryot). Следующий шаг, и в прямом смысле тоже, — [ходьба](/ru/lessons/robo-hodba).
