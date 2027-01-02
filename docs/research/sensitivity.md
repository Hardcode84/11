<!-- SPDX-License-Identifier: Apache-2.0 -->

# Sensitivity to rounding in flight replays

[Research record](README.md) · Results apply to the test conditions in this report.

These runs used the original tank model. The position differences measure sensitivity to input changes. Use an independent reference to measure accuracy.

[checkMeeting](../../tests/game/rendezvous.crs) launches two Surveyors one orbital period and one tick apart. Calculate the expected lead from the launch interval and the orbit of the second vehicle. Compare the relative position vectors within 0.01 m. The original tank model gave 17.750198 m. In precision tests with that model and one worker, the range was 17.753722 m. In `pointNose`, conversion of the local direction and transverse length to `f32` gave 36.325516 m. Use of `f32` for only the angle calculation gave 46.445460 m. Both changes together gave 21.296226 m. Keep the local direction, transverse length and angle calculation in `f64`. Convert the resulting angle to `f32` for the steering gain.

The flight raster uses the [RCS mesh](../../src/render/rcs.crs). Keep the outlet radius factor of 0.32 in `f64` until you calculate the rim vertices. With this factor, the initial Surveyor range was 17.753722 m. Rounding only the factor to `f32` changed the range to 24.051410 m. For example, a rim coordinate of 1.32 rounds to 1.32000005 in `f32`. If you round the factor first, the coordinate rounds to 1.31999993. Use `f32` for particle sizes.

## Stock ascent replay

Use [checkPresetSteps](../../tests/game/controllers.crs) with the stock controller and the flight raster. Check that the controller releases each stage on the first callback after fuel depletion. Check that the engine stops on the first callback after the vehicle reaches a closed orbit with a periapsis above 80 km. The apoapsis must be below 110 km. See the [flight results](pressure-trials.md#flight-results-with-one-force-calculation-per-tick) for a sample run.

The table gives results for the original tank model with a damping ratio of 0.1 and one worker. Each row changes one input or calculation from the reference run. For an input, round it to `f32` and convert it back before use.

| Change | Core separation tick | Cutoff tick | Apoapsis (m) |
| --- | ---: | ---: | ---: |
| Reference | 6039 | 14178 | 92627.672 |
| Gimbal limit, 0.085 rad | 6037 | 14177 | 92650.640 |
| Beam damping ratio, 0.1 | 6032 | 14175 | 92681.488 |
| Servo speed, 1.8 rad/s | 6039 | 14178 | 92627.672 |
| Sea level density, 1.2 kg/m³ | 6032 | 14175 | 92681.448 |
| Exponential in the density calculation | 6031 | 14175 | 92683.288 |
| Complete density calculation | 6036 | 14176 | 92664.024 |
