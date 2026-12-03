"""Checks a running AirSimNH and calibrates ClockSpeed for this Mac.

    python check_sim.py        (course Python env, simulator already started)

Checks the RPC connection, GPS, IMU and that the car moves. Then it drives 5 s in the same 0.1 s
steps as the course Manager and measures how much sim time one step really takes. Under Wine
AirSim pauses a frame or two late, so a step is longer than 0.1 s; a Kalman filter with dt = 0.1
then over-estimates the speed. ClockSpeed in settings.json scales this back to ~0.1 s.
"""
import json
import time
import airsim
import numpy as np

c = airsim.CarClient()
c.confirmConnection()
c.enableApiControl(True, "TestCar")
c.simPause(True)

gps = c.getGpsData("Gps", "TestCar").gnss.geo_point
imu = c.getImuData("IMU", "TestCar").linear_acceleration
print("GPS lat/lon:", gps.latitude, gps.longitude)
print("IMU acc (body, at rest ~ [0, 0, -9.8]):", imu.x_val, imu.y_val, imu.z_val)
start = c.getCarState("TestCar").kinematics_estimated.position

ctrl = airsim.CarControls()
ctrl.throttle = 0.5
c.setCarControls(ctrl, "TestCar")
stamps = [c.getCarState("TestCar").timestamp]
for _ in range(50):  # same stepping as manager.Manager.update()
    c.simContinueForTime(0.1)
    while not c.simIsPause():
        time.sleep(0.05)
    stamps.append(c.getCarState("TestCar").timestamp)

state = c.getCarState("TestCar")
moved = state.kinematics_estimated.position.distance_to(start)
step = np.diff(stamps) / 1e9
clock = json.loads(c.getSettingsString()).get("ClockSpeed", 1.0)
print(f"after 5 s at throttle 0.5: speed {state.speed:.2f} m/s, moved {moved:.2f} m")
print(f"sim time per 0.1 s step: mean {step.mean():.3f} s, min {step.min():.3f}, max {step.max():.3f}")
print(f"ClockSpeed now {clock:g} -> for 0.1 s steps use ClockSpeed {clock * 0.1 / step.mean():.2f}")

c.reset()
c.enableApiControl(False, "TestCar")
c.simPause(False)
assert abs(imu.z_val + 9.8) < 1.0, "IMU gravity missing"
assert moved > 1.0 and state.speed > 1.0, "car did not move"
print("OK" if abs(step.mean() - 0.1) < 0.015 else "OK, but recalibrate ClockSpeed (see above)")
