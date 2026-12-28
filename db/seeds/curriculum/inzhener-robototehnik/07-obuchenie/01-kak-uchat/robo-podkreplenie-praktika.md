---
title: "Тележка учится держать шест: практика"
position: 2
kind: practice
difficulty: beginner
resources:
  - title: "Google DeepMind — Specification gaming: the flip side of AI ingenuity"
    url: "https://deepmind.google/blog/specification-gaming-the-flip-side-of-ai-ingenuity/"
    kind: article
    required: true
    language: en
    note: "Примеры, где модель выполнила награду, а не замысел: перевёрнутый кубик Lego и лодка, кружащая на месте."
  - title: "Sutton, Barto — Reinforcement Learning: An Introduction"
    url: "http://incompleteideas.net/book/the-book-2nd.html"
    kind: book
    required: false
    language: en
    note: "Основной учебник по обучению с подкреплением, авторы выкладывают PDF бесплатно. Начни с глав 1 и 3."
  - title: "OpenAI Spinning Up — Key Concepts in RL"
    url: "https://spinningup.openai.com/en/latest/spinningup/rl_intro.html"
    kind: course
    required: false
    language: en
    note: "Политика, награда, эпизод: те же слова, что здесь, с формулами."
terms:
  - term: "CEM"
    full: "Cross-Entropy Method, метод перекрёстной энтропии"
    note: "Пробуем много случайных наборов чисел, оставляем лучшие и пробуем рядом с ними."
---
Обучение с подкреплением на тележке с шестом: четыре числа, минута на ноутбуке и робот, который нашёл лазейку в награде.
---
Тележка должна удержать шест вертикально. Правило у неё из четырёх чисел, и ты их не подбираешь: компьютер найдёт их сам примерно за минуту. А потом ты чуть перепишешь награду, и тот же алгоритм научится ронять шест за полсекунды.

## Что учится

Тележка знает четыре вещи: где стоит, на сколько наклонён шест, как быстро едет и как быстро падает шест. Сила на колёсах равна их сумме с весами:

*сила = w1 × положение + w2 × наклон + w3 × скорость + w4 × скорость наклона*

Это **политика**, правило «что вижу → что делаю». Четыре веса и есть всё, что нужно найти. За каждый шаг, пока шест не упал, тележка получает **награду** в одно очко. Попытка (**эпизод**) кончается, если наклон больше 0,21 рад (12°), тележка уехала дальше 2,4 м или прошло 500 шагов по 0,02 с.

Искать будем [методом перекрёстной энтропии](https://spinningup.openai.com/en/latest/spinningup/rl_intro.html) (CEM): взять 40 случайных наборов весов, каждый испытать с трёх слегка разных стартов, оставить 8 лучших и разбросать следующие 40 вокруг них. Производных и нейросетей здесь нет.

## Задание

**Цель.** Обучить тележку, проверить её на незнакомых стартах и увидеть, как она обходит плохую награду.

**Понадобится:** папка `robot` из [первой практики](/ru/lessons/robo-pervyy-gumanoid-praktika) и Python. Видеокарта не нужна.

```bash
pip install mujoco numpy
```

**Шаги:**
1. Создай `learn.py`:

```python
import time

import mujoco
import numpy as np

XML = """
<mujoco>
  <option timestep="0.02"/>
  <worldbody>
    <body name="cart">
      <joint name="slide" type="slide" axis="1 0 0"/>
      <geom type="box" size="0.2 0.1 0.05" mass="1"/>
      <body name="pole">
        <joint name="hinge" type="hinge" axis="0 1 0"/>
        <geom type="capsule" fromto="0 0 0 0 0 1" size="0.03" mass="0.1"/>
      </body>
    </body>
  </worldbody>
  <actuator><motor joint="slide" gear="10" ctrlrange="-1 1" ctrllimited="true"/></actuator>
</mujoco>
"""

model = mujoco.MjModel.from_xml_string(XML)
data = mujoco.MjData(model)


def episode(weights, start, reward):
    mujoco.mj_resetData(model, data)
    data.qpos[:], data.qvel[:] = start[:2], start[2:]
    total = 0.0
    for step in range(500):
        state = np.concatenate([data.qpos, data.qvel])
        data.ctrl[0] = np.clip(weights @ state, -1, 1)
        mujoco.mj_step(model, data)
        x, angle = data.qpos
        total += reward(x, angle, data.ctrl[0])
        if abs(x) > 2.4 or abs(angle) > 0.21:
            break
    return total, step + 1


def alive(x, angle, force):
    return 1.0


def train(reward, generations, seed=0):
    rng = np.random.default_rng(seed)
    mean, spread = np.zeros(4), np.ones(4)
    for generation in range(1, generations + 1):
        starts = rng.uniform(-0.05, 0.05, (3, 4))
        population = rng.normal(mean, spread, (40, 4))
        results = np.array([[episode(w, s, reward) for s in starts] for w in population])
        score, steps = results[..., 0].mean(axis=1), results[..., 1].mean(axis=1)
        elite = population[np.argsort(score)[-8:]]
        mean, spread = elite.mean(axis=0), elite.std(axis=0) + 0.05
        print(f"поколение {generation:2}: в среднем по отряду {steps.mean():5.1f} шагов, "
              f"у лучших восьми {np.sort(steps)[-8:].mean():5.1f}, "
              f"очки лучшего {score.max():8.1f}")
    return mean


def check(weights, spread, trials=100):
    rng = np.random.default_rng(1)
    steps = [episode(weights, rng.uniform(-spread, spread, 4), alive)[1] for _ in range(trials)]
    print(f"старт ±{spread}: продержался все 500 шагов в {sum(s == 500 for s in steps)} из {trials}")


began = time.time()
weights = train(alive, 10)
print("веса:", weights.round(2))
for spread in (0.05, 0.15, 0.3):
    check(weights, spread)
print(f"время: {time.time() - began:.0f} с")
```

2. Запусти `python learn.py`. Результат роста по поколениям (у тебя числа совпадут, если версии те же):

| Поколение | Средний по отряду, шагов | Лучшие восемь, шагов |
|---|---|---|
| 1 | 48 | 127 |
| 3 | 235 | 464 |
| 5 | 465 | 500 |
| 10 | 487 | 500 |

Найденные веса: −0,18; 1,27; 0,94; 3,09. Большой вес у скорости наклона: тележка реагирует не только на то, где шест сейчас, но и на то, куда он *падает*.

3. Посмотри на проверку. Учили на стартах ±0,05, и там все 100 попыток из 100. На ±0,15 выжило 78, на ±0,3 только 38. Тележка хорошо умеет то, что видела, и хуже — то, чего не видела. У [гуманоида](/ru/lessons/robo-pochemu-gumanoid-padaet) та же беда, только чисел не четыре.
4. Теперь испорти награду. Тебе не нравится, что тележка тратит силу и гуляет по рельсу, и ты штрафуешь за всё сразу. Добавь над строкой `began = time.time()`:

```python
def penalty(x, angle, force):
    return -(angle**2 + 0.1 * x**2 + 0.1 * force**2)
```

и замени `train(alive, 10)` на `train(penalty, 10)`. **Сначала запиши прогноз:** тележка станет стоять ровнее, спокойнее или хуже?

5. Запусти и посмотри на число шагов. В первом поколении лучшие восемь держались 127 шагов, к десятому — 36. Проверка `check` скажет: ноль успешных из 100. Средняя жизнь такой тележки по нашему замеру 27 шагов, это полсекунды.

![Два ряда по четыре кадра: сверху тележка держит шест вертикально, снизу шест быстро заваливается вправо](/lesson-images/robo-cartpole-reward.webp)
*Сверху веса с наградой «шаг прожит», снизу — со штрафом. Кадры из MuJoCo, модель описана в скрипте.*

6. Найди лазейку. За каждый шаг только отнимают очки, а упавшему шесту штраф больше не начисляют. Выгоднее всего умереть быстро. Честная тележка за 500 шагов набирает в среднем −5,4 очка, а та, что сразу роняет шест, −0,28.
7. Почини одним знаком: добавь награду за жизнь.

```python
def fixed(x, angle, force):
    return 1 + penalty(x, angle, force)
```

Замени `train(penalty, 10)` на `train(fixed, 10)`. Мы повторили это на пяти случайных зёрнах: со штрафом тележка падала за 26–29 шагов, с исправленной наградой все пять раз держала 500 на стартах ±0,05.

**Что сдать.** Записью в журнал: веса и три результата проверки, твой прогноз из шага 4, средняя длина эпизода после штрафа и исправление своими словами.

**Самопроверка.**
- Ты можешь объяснить, почему штраф без награды за жизнь выгоднее всего «не жить»?
- Почему тележка с ±0,3 справляется хуже, чем с ±0,05?
- Придумай свою награду за тот же замысел. Что в ней выгоднее сделать, чем держать шест?

### Ответы

Лазейка возникает, когда конец эпизода выгоднее продолжения: сравни сумму очков «жить долго» и «закончить сразу». На ±0,3 многие старты уже за пределом угла 0,21 рад или близко к нему, и обучение их не видело. Награду всегда проверяют на том, чего не хотели получить. Алгоритм, который ищет лучше, найдёт дыру быстрее.

Дальше — [обучение по показу](/ru/lessons/robo-obuchenie-po-pokazu-praktika), где награды нет, а ловушка другая.
