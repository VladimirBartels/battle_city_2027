#!/usr/bin/env python3
"""Prints the ID of the iPhone or iPad connected to this Mac, or nothing if there is none.

    connected_device.py <file made by `xcrun devicectl list devices --json-output`>

Of several devices, one connected with a cable comes first. Simulators are in the list as well and do not count.
"""
import json
import sys


def connected_device(listing: dict) -> str:
    found = []
    for device in listing.get("result", {}).get("devices", []):
        properties = device.get("properties", {})
        # The second name of each is the one of older versions of Xcode.
        hardware = properties.get("hardware") or device.get("hardwareProperties", {})
        connection = properties.get("connection") or device.get("connectionProperties", {})
        if hardware.get("platform") != "iOS" or hardware.get("reality") != "physical" or "udid" not in hardware:
            continue
        # A device without a way of transport is known to this Mac, but not here now.
        transport = connection.get("transportType")
        if transport is None or connection.get("pairingState") != "paired":
            continue
        found.append((transport != "wired", hardware["udid"]))
    return min(found)[1] if found else ""


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8") as file:
        print(connected_device(json.load(file)))
