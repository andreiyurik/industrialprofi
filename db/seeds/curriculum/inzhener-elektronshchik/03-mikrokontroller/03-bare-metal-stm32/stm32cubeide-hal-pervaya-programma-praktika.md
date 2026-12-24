---
title: "STM32CubeIDE и HAL: первая программа без Arduino"
position: 2
kind: practice
difficulty: intermediate
resources:
  - title: "UM1718 — STM32CubeMX user manual"
    url: "https://www.st.com/resource/en/user_manual/um1718-stm32cubemx-for-stm32-configuration-and-initialization-c-code-generation-stmicroelectronics.pdf"
    kind: doc
    required: true
    language: en
    note: "Создание проекта, настройка выводов и генерация кода. Читать выборочно."
  - title: "UM2609 — STM32CubeIDE user guide"
    url: "https://www.st.com/resource/en/user_manual/um2609-stm32cubeide-user-guide-stmicroelectronics.pdf"
    kind: doc
    required: false
    language: en
    note: "Импорт проекта, сборка, прошивка и отладка."
  - title: "STM32CubeIDE"
    kind: software
    required: true
    language: en
    note: "Скачивается с сайта ST вместе с отдельной программой STM32CubeMX. Установи обе заранее."
  - title: "UM1075 — ST-LINK/V2 user manual"
    url: "https://www.st.com/resource/en/user_manual/um1075-stlinkv2-incircuit-debuggerprogrammer-for-stm8-and-stm32-stmicroelectronics.pdf"
    kind: doc
    required: true
    language: en
    note: "Программатор-отладчик: сигналы разъёма SWD. На платах Nucleo он уже встроен."
---
Первая прошивка STM32 на HAL: настрой выводы в CubeMX, прошей по SWD и перенеси тревогу по температуре на чип Термосторожа.
---
Здесь прошивка переезжает на [тот же микроконтроллер](/ru/lessons/zachem-uhodit-s-arduino-na-stm32), что встанет на твою плату. Выводы назначай сразу так, как они пойдут в схему:

| Вывод STM32G030F6P6 | Ножка корпуса | Что на нём |
|---|---|---|
| PA0 | 7 | средняя точка термистора, вход АЦП |
| PA1 | 8 | кнопка на землю, внутренняя подтяжка вверх |
| PA2 | 9 | по желанию: UART в компьютер через адаптер USB-UART на 3,3 В |
| PA4 | 11 | светодиод через 330 Ом |
| PA6 | 13 | затвор силового ключа через 330 Ом |
| PB6, PB7 | 20, 1 | I2C: SCL и SDA для экрана |
| PA13, PA14 | 18, 19 | SWD: не занимать |

## Задание

**Цель.** Пройти путь от пустого проекта до работающей тревоги на STM32.

**Понадобится:**
- отладочная плата на STM32G030 (или NUCLEO-G031K8), ST-LINK, если он не встроен, и USB-кабель;
- компьютер со STM32CubeMX и STM32CubeIDE;
- макетная плата, перемычки, источник 5 В для пищалки с общим проводом GND;
- термистор и резистор 10 кОм 1 %, светодиод с резистором 330 Ом, кнопка;
- ключ из [практики про транзистор](/ru/lessons/tranzistornyy-klyuch-praktika): AO3400A, 330 Ом в затвор, 100 кОм на землю, пищалка с диодом.

Делитель питай от 3,3 В, не от 5 В.

**Шаги:**
1. В CubeMX выбери свой микроконтроллер, назначь PA4 выходом, в Project Manager укажи тулчейн STM32CubeIDE и сгенерируй проект.
2. Импортируй его в CubeIDE. Найди `main.c` и цикл `while (1)`. Свой код пиши только между комментариями `USER CODE BEGIN` и `END` — остальное перезапишет следующая генерация.
3. Мигни светодиодом:

```c
HAL_GPIO_TogglePin(GPIOA, GPIO_PIN_4);
HAL_Delay(500);
```

4. Подключи ST-LINK: SWDIO, SWCLK, GND и 3,3 В. У фирменного программатора вывод 3,3 В только измеряет напряжение платы, у дешёвых клонов сам выдаёт питание: не соединяй его с платой, уже запитанной от другого источника. Прошей. Поставь точку останова на строке переключения и пройди несколько шагов.
5. Вернись в CubeMX: PA0 — вход АЦП, PA6 — выход, PA1 — GPIO_EXTI1, прерывание по спаду с подтяжкой вверх. На вкладке NVIC включи **EXTI line 0 and line 1**, без этого прерывание не придёт. В настройках ADC1 задай время выборки (Sampling Time) 39,5 такта: делитель с термистором — источник с сопротивлением до 10 кОм, а самая короткая выборка рассчитана на десятки ом. По таблице даташита 39,5 такта хватает до 15 кОм. Сгенерируй заново и обнови проект в IDE.
6. Откалибруй АЦП и читай датчик:

```c
HAL_ADCEx_Calibration_Start(&hadc1);

HAL_ADC_Start(&hadc1);
HAL_ADC_PollForConversion(&hadc1, 10);
uint32_t code = HAL_ADC_GetValue(&hadc1);
```

Калибровка — один раз до цикла, остальное в цикле. Число теперь от 0 до 4095: при 25 °C около 2048, при 40 °C около 2676.

7. Перенеси гистерезис: тревога включается при коде выше 2676, выключается ниже 2600 (около 38 °C). Добавь проверку датчика: код меньше 100 (обрыв) или больше 3995 (замыкание) тоже включает тревогу. Для проверки пальцами временно возьми порог 30 °C — посчитай код сам.
8. Добавь кнопку, которая выключает пищалку до следующего превышения. Светодиод при этом продолжает мигать, поэтому `HAL_Delay` убирается: пока программа спит, она ничего не решает. Вместо паузы сравнивают время по `HAL_GetTick()`.

До `main`, в блоке `USER CODE BEGIN 0`:

```c
volatile uint8_t button_pressed = 0;

void HAL_GPIO_EXTI_Falling_Callback(uint16_t GPIO_Pin)
{
  if (GPIO_Pin == GPIO_PIN_1) button_pressed = 1;
}
```

У STM32G0 функции обратного вызова для фронта и спада разные. Привычная по примерам для других семейств `HAL_GPIO_EXTI_Callback` здесь не вызывается никогда.

Перед циклом:

```c
uint32_t last_blink = 0;
uint8_t alarm = 0;
uint8_t muted = 0;
```

Тело `while (1)` целиком — оно заменяет мигание, паузу и чтение из прошлых шагов:

```c
if (HAL_GetTick() - last_blink >= 500) {
  last_blink = HAL_GetTick();
  HAL_GPIO_TogglePin(GPIOA, GPIO_PIN_4);
}

HAL_ADC_Start(&hadc1);
HAL_ADC_PollForConversion(&hadc1, 10);
uint32_t code = HAL_ADC_GetValue(&hadc1);

if (code < 100 || code > 3995 || code > 2676) {
  alarm = 1;
} else if (code < 2600) {
  alarm = 0;
  muted = 0;
}

if (button_pressed) {
  button_pressed = 0;
  muted = alarm;
}

HAL_GPIO_WritePin(GPIOA, GPIO_PIN_6, (alarm && !muted) ? GPIO_PIN_SET : GPIO_PIN_RESET);
```

9. Вынь термистор, потом замкни его место перемычкой. Оба раза пищалка должна гудеть.

**Что сдать.** Записью в журнал: плата и чип; что не получилось с первого раза и как нашёл причину; рассчитанный код для 30 °C; значение `code`, увиденное в отладчике при комнатной температуре.

**Самопроверка.**
- Останавливается ли программа на точке и видно ли значение переменной?
- Кнопка отвечает сразу, в любой момент?
- После сброса и пока идёт прошивка пищалка молчит? Если нет — проверь резистор с затвора на землю.

Если программатор не видит чип: проверь общий провод, не перепутаны ли SWDIO и SWCLK, есть ли 3,3 В на плате и не занял ли твой код PA13 или PA14.

Устройство работает, но показывает температуру только отладчику. Перед экраном разберись, [чем смотреть на то, что не работает](/ru/lessons/otladka-swd-oscillograf-logicheskiy-analizator).
