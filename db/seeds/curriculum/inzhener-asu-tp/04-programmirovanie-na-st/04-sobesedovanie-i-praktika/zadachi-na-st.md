---
title: "Практика: короткие задачи на ST"
position: 2
kind: practice
difficulty: beginner
resources:
  - title: "CODESYS Online Help — Structured Text (ST), Extended Structured Text (ExST)"
    url: "https://content.helpme-codesys.com/en/CODESYS%20Development%20System/_cds_f_programming_language_st.html"
    kind: tool
    required: false
---
Задачи на Structured Text с разбором: масштабирование, выбор насоса, счётчик пусков, защёлка аварии и стейт-машина на учебной насосной станции.
---
Пять задач, каждая на один приём. Такие же куски ты будешь писать на пусконаладке и на собеседовании: пересчитать сигнал, выбрать насос, не потерять аварию.

## Задание

### Цель

Написать пять коротких программ на ST для [учебной насосной станции](/ru/lessons/uchebnaya-nasosnaya-stanciya) и проверить каждую на крайних случаях.

### Понадобится

CODESYS с режимом симуляции или лист бумаги. Железо не нужно.

### Как работать

Сначала напиши своё решение, потом прогони его по строкам «Проверь себя» и только после этого открывай ответ. Решений у каждой задачи несколько, образец показывает одно.

### Задача 1. Метры и бары

LT1 показывает уровень 0–3 м, PT1 давление 0–10 бар, а модуль AI отдаёт по обоим числа от 0 до 32767.

Напиши `FUNCTION ScaleAnalog`, которая годится для обоих датчиков.

*Подсказка: переводи в `REAL` до вычитания и деления. Подумай, что будет, если границы сырого диапазона перепутали и задали одинаковыми.*

Проверь себя: 16384 это около 1,5 м и около 5 бар.

### Ответы

```iecst
FUNCTION ScaleAnalog : REAL
VAR_INPUT
    raw     : INT;
    raw_min : INT;
    raw_max : INT;
    eng_min : REAL;
    eng_max : REAL;
END_VAR

IF raw_max = raw_min THEN
    ScaleAnalog := eng_min;
ELSE
    ScaleAnalog := eng_min
        + (INT_TO_REAL(raw) - INT_TO_REAL(raw_min))
        / (INT_TO_REAL(raw_max) - INT_TO_REAL(raw_min))
        * (eng_max - eng_min);
END_IF;
```

```iecst
level_m      := ScaleAnalog(level_raw, 0, 32767, 0.0, 3.0);
pressure_bar := ScaleAnalog(pressure_raw, 0, 32767, 0.0, 10.0);
```

Обрыв датчика функция не ловит: 0 она честно превратит в 0 м. Исправность канала проверяют отдельно.

### Задача 2. Какой насос пускать

Н2 годами стоит в резерве, а Н1 изнашивается. Пускать надо исправный насос с меньшей наработкой.

Заведи структуру с полями `fault` и `hours` и напиши функцию, которая по массиву из двух насосов возвращает номер, а если оба в аварии, 0.

*Подсказка: заведи переменную «лучший пока номер» и начни с нуля.*

Проверь себя: наработка 100 и 40 ч даёт 2; при аварии Н2 даёт 1; две аварии дают 0; равная наработка даёт 1.

### Ответы

```iecst
TYPE ST_Pump :
STRUCT
    fault : BOOL;
    hours : DINT;
END_STRUCT
END_TYPE
```

```iecst
FUNCTION SelectPump : INT
VAR_INPUT
    pumps : ARRAY[1..2] OF ST_Pump;
END_VAR
VAR
    i    : INT;
    best : INT;
END_VAR

best := 0;
FOR i := 1 TO 2 DO
    IF NOT pumps[i].fault THEN
        IF best = 0 THEN
            best := i;
        ELSIF pumps[i].hours < pumps[best].hours THEN
            best := i;
        END_IF;
    END_IF;
END_FOR;
SelectPump := best;
```

Два вложенных `IF` здесь нужны: пока `best` равен 0, элемента `pumps[best]` не существует. Вызывай функцию в момент пуска и запоминай номер. Если спрашивать в каждом скане, насосы начнут меняться на ходу.

### Задача 3. Счётчик пусков

Механик спрашивает, сколько раз пускался Н1. Число должно пережить загрузку новой версии программы.

Считай пуски по контакту пускателя `pump1_on`.

*Подсказка: пуск это момент включения, а не состояние «включён».*

Проверь себя: насос проработал 1000 сканов, счётчик вырос на 1.

### Ответы

В объекте Persistent Variables:

```iecst
VAR_GLOBAL PERSISTENT RETAIN
    p1_starts : UDINT;
END_VAR
```

В программе:

```iecst
VAR
    pump1_on : BOOL;
    on_edge  : R_TRIG;
END_VAR

on_edge(CLK := pump1_on);
IF on_edge.Q THEN
    p1_starts := p1_starts + 1;
END_IF;
```

Считается по `pump1_on`, а не по команде `pump1`: команда без сработавшего пускателя пуском не является. Если контроллер перезапустить при уже включённом пускателе, счётчик прибавит лишнюю единицу.

### Задача 4. Защёлка аварии

Вода в приёмном резервуаре пропала на секунду и вернулась. Оператор должен об этом узнать, а авария сама гаснуть не должна.

Напиши `FUNCTION_BLOCK FB_Alarm` с входами «причина» и «сброс» и выходом «авария активна». Авария снимается новым нажатием сброса и только без причины.

*Подсказка: порядок двух `IF` решает, кто главнее.*

Проверь себя: сброс при живой причине ничего не меняет; кнопку зажали до того, как причина ушла, и держат: авария остаётся до нового нажатия.

### Ответы

```iecst
FUNCTION_BLOCK FB_Alarm
VAR_INPUT
    cause : BOOL;
    ack   : BOOL;
END_VAR
VAR_OUTPUT
    active : BOOL;
END_VAR
VAR
    ack_edge : R_TRIG;
END_VAR

ack_edge(CLK := ack);
IF ack_edge.Q THEN
    active := FALSE;
END_IF;
IF cause THEN
    active := TRUE;
END_IF;
```

Причина записана последней, поэтому сильнее сброса. На каждую причину нужен свой экземпляр:

```iecst
water_alarm(cause := NOT water_ok, ack := ack_btn);
estop_alarm(cause := NOT estop_ok, ack := ack_btn);
alarm := water_alarm.active OR estop_alarm.active;
```

### Задача 5. Пускатель не сработал

Контроллер включил KL1, а пускатель KM1 не притянулся. Без обратной связи программа будет считать, что насос качает.

Напиши `FUNCTION_BLOCK FB_Pump` со стейт-машиной: стоит, пускается, работает, авария. Если `pump1_on` не пришёл за 3 секунды или пропал на ходу, это авария. Снимается она кнопкой сброса.

*Подсказка: таймеру подай условие «состояние равно пуску». Выход на насос вычисли один раз после `CASE`.*

Проверь себя: обратной связи нет, через 3 с команда снята; сняли команду во время пуска: аварии нет; в `state` мусор: насос стоит.

### Ответы

```iecst
TYPE E_PumpState :
    (PS_Off, PS_Starting, PS_Running, PS_Fault);
END_TYPE
```

```iecst
FUNCTION_BLOCK FB_Pump
VAR_INPUT
    run_cmd  : BOOL;
    permit   : BOOL;
    feedback : BOOL;
    ack      : BOOL;
END_VAR
VAR_OUTPUT
    cmd   : BOOL;
    fault : BOOL;
END_VAR
VAR
    state    : E_PumpState;
    start_t  : TON;
    ack_edge : R_TRIG;
END_VAR

ack_edge(CLK := ack);
start_t(IN := state = PS_Starting, PT := T#3S);

CASE state OF
    PS_Off:
        IF run_cmd AND permit THEN
            state := PS_Starting;
        END_IF;

    PS_Starting:
        IF NOT run_cmd OR NOT permit THEN
            state := PS_Off;
        ELSIF feedback THEN
            state := PS_Running;
        ELSIF start_t.Q THEN
            state := PS_Fault;
        END_IF;

    PS_Running:
        IF NOT run_cmd OR NOT permit THEN
            state := PS_Off;
        ELSIF NOT feedback THEN
            state := PS_Fault;
        END_IF;

    PS_Fault:
        IF ack_edge.Q AND NOT feedback THEN
            state := PS_Off;
        END_IF;

ELSE
    state := PS_Fault;
END_CASE;

cmd := (state = PS_Starting) OR (state = PS_Running);
fault := state = PS_Fault;
```

Блок сам не помнит, что после сброса нужен новый ПУСК. Это делает вызывающий код: любая авария снимает режим «авто».

```iecst
start_edge(CLK := start_btn);
auto_mode := (start_edge.Q OR auto_mode) AND stop_btn
    AND NOT (water_alarm.active OR estop_alarm.active OR p1.fault);

p1(run_cmd := auto_mode AND need_water,
   permit := water_ok AND estop_ok AND level_ok,
   feedback := pump1_on,
   ack := ack_btn);
pump1 := p1.cmd;
```

`level_ok` равен `FALSE` при обрыве датчика уровня: без него программа приняла бы обрыв за пустой бак и включила насос. `need_water` это гистерезис по уровню: включить ниже 0,5 м, выключить выше 2,8 м. Приварившийся пускатель, когда команды нет, а `pump1_on` равен `TRUE`, этот блок не замечает. Добавь такую проверку сам.

## Что сдать

Запись в журнал: тексты пяти решений и результат строк «Проверь себя» по каждому.

## Самопроверка

- каждая строка «Проверь себя» даёт ожидаемый результат;
- у каждого таймера и триггера свой экземпляр, и он вызывается в каждом скане;
- в `CASE` есть ветка `ELSE`;
- команда на насос записывается в одном месте.
