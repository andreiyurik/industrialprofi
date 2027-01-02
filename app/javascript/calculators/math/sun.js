const RAD = Math.PI / 180
const DAYS_BEFORE_MONTH = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]

export const HORIZON = -0.833
export const GOLDEN_TOP = 6
export const GOLDEN_BOTTOM = -4
export const BLUE_BOTTOM = -6

export function solarDay({ lat, lon, tz, month, day }) {
  const number = DAYS_BEFORE_MONTH[month - 1] + day
  const g = (2 * Math.PI / 365) * (number - 1)
  const declination =
    0.006918 - 0.399912 * Math.cos(g) + 0.070257 * Math.sin(g) -
    0.006758 * Math.cos(2 * g) + 0.000907 * Math.sin(2 * g) -
    0.002697 * Math.cos(3 * g) + 0.00148 * Math.sin(3 * g)
  const equationOfTime =
    229.18 * (0.000075 + 0.001868 * Math.cos(g) - 0.032077 * Math.sin(g) -
      0.014615 * Math.cos(2 * g) - 0.040849 * Math.sin(2 * g))
  const correction = (4 * (lon - 15 * tz) + equationOfTime) / 60
  const phi = lat * RAD
  const noon = 12 - correction

  const hourAngle = (clock) => (clock - noon) * 15 * RAD

  const altitude = (clock) =>
    Math.asin(
      Math.sin(phi) * Math.sin(declination) +
      Math.cos(phi) * Math.cos(declination) * Math.cos(hourAngle(clock))
    ) / RAD

  const azimuth = (clock) => {
    const h = hourAngle(clock)
    const angle = Math.atan2(Math.sin(h), Math.cos(h) * Math.sin(phi) - Math.tan(declination) * Math.cos(phi))
    return (angle / RAD + 540) % 360
  }

  const hoursFromNoon = (height) => {
    const cos =
      (Math.sin(height * RAD) - Math.sin(phi) * Math.sin(declination)) /
      (Math.cos(phi) * Math.cos(declination))
    return Math.acos(Math.max(-1, Math.min(1, cos))) / RAD / 15
  }

  const band = (top, bottom) => {
    const from = hoursFromNoon(top)
    const to = hoursFromNoon(bottom)
    return to - from < 1 / 60 ? null : { from, to }
  }

  return {
    noon,
    altitude,
    azimuth,
    hoursFromNoon,
    band,
    noonAltitude: altitude(noon)
  }
}
