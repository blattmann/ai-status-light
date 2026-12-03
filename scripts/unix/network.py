"""Discover and diagnose an AI Status Light on the local network."""

import http.client
import ipaddress
import json
import os
from pathlib import Path
import shlex
import socket
import stat
import sys
import tempfile


def resolve_ipv4(host):
    try:
        return socket.getaddrinfo(host, 80, socket.AF_INET, socket.SOCK_STREAM)[0][4][0]
    except OSError:
        return None


def probe(host, ip, label):
    if not ip:
        print(f"WARN  {label} does not resolve to an IPv4 address: {host}")
        return False

    print(f"PASS  {label} resolves: {host} -> {ip}")
    try:
        with socket.create_connection((ip, 80), timeout=3):
            print(f"PASS  TCP port 80 is reachable at {ip}")
    except OSError as error:
        print(f"WARN  TCP port 80 is unreachable at {ip} ({error})")
        return False

    connection = http.client.HTTPConnection(ip, timeout=5)
    try:
        connection.request("GET", "/", headers={"Host": host})
        with connection.getresponse() as response:
            status = response.status
        if 200 <= status < 300:
            print(f"PASS  {label} dashboard responded with HTTP {status} at http://{host}/")
            return True
        print(f"WARN  {label} dashboard returned HTTP {status} at http://{host}/")
    except (OSError, http.client.HTTPException, ValueError) as error:
        print(f"WARN  {label} TCP connection succeeded but the dashboard HTTP request failed ({error})")
    finally:
        connection.close()
    print(f"INFO  Open http://{ip}/ in a browser on this computer to check the dashboard.")
    return False


def print_current_status(host, ip):
    connection = http.client.HTTPConnection(ip, timeout=5)
    try:
        connection.request("GET", "/text_sensor/current_status", headers={"Host": host})
        with connection.getresponse() as response:
            if 200 <= response.status < 300:
                print(f"PASS  Current status endpoint responded with HTTP {response.status}")
                return
    except (OSError, http.client.HTTPException, ValueError):
        pass
    finally:
        connection.close()
    print(f"INFO  Dashboard is reachable. Current status is unavailable at http://{host}/text_sensor/current_status")


def refresh_ip(path, config, command):
    hostname = config.get("hostname")
    ip = resolve_ipv4(hostname) if hostname else None
    if ip:
        print(f"PASS  Configured hostname resolves: {hostname} -> {ip}")
    if not ip or not probe(ip, ip, "Discovered IP"):
        print(f"WARN  Could not verify the light over HTTP. Run {command} refresh-ip once it is online.")
        return 1

    if ip == config.get("fallback_ip"):
        print(f"PASS  Fallback IP is already {ip} in {path}")
        return 0

    config["fallback_ip"] = ip
    mode = stat.S_IMODE(path.stat().st_mode)
    output = tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent, delete=False)
    temporary_path = Path(output.name)
    try:
        with output:
            os.fchmod(output.fileno(), mode)
            json.dump(config, output, indent=2, ensure_ascii=False)
            output.write("\n")
        temporary_path.replace(path)
    finally:
        if temporary_path.exists():
            temporary_path.unlink()
    print(f"PASS  Saved fallback IP {ip} in {path}")
    return 0


def doctor(config, command):
    hostname = config.get("hostname")
    fallback = config.get("fallback_ip")
    if hostname:
        print(f"PASS  Configured hostname: {hostname}")
    else:
        print("FAIL  hostname is missing from the configuration")
    if fallback:
        print(f"PASS  Configured fallback IP: {fallback}")
    else:
        print("WARN  No fallback_ip is configured")

    primary_ip = resolve_ipv4(hostname) if hostname else None
    primary_ok = probe(hostname, primary_ip, "Configured hostname") if hostname else False

    fallback_ip = None
    fallback_ok = False
    if fallback:
        try:
            fallback_ip = str(ipaddress.IPv4Address(fallback))
        except (ipaddress.AddressValueError, TypeError):
            print(f"WARN  Configured fallback is not a valid IPv4 address: {fallback}")
        if fallback_ip == hostname:
            fallback_ok = primary_ok
        elif fallback_ip:
            fallback_ok = probe(fallback, fallback_ip, "Fallback IP")

    if primary_ok and primary_ip != fallback_ip:
        print(f"WARN  Hostname responds at {primary_ip}. Configured fallback IP: {fallback or '(none)'}.")
        print(f"INFO  Run {command} refresh-ip to update the fallback in this profile.")
    if primary_ok:
        print_current_status(hostname, primary_ip)
    elif fallback_ok:
        print_current_status(fallback, fallback_ip)
    else:
        print("FAIL  The dashboard is not reachable through the hostname or fallback IP")
        if not primary_ip:
            print("INFO  Check the configured hostname and the D1 Mini's IP in your router.")
        for target in dict.fromkeys(filter(None, (hostname, fallback_ip))):
            url = shlex.quote(f"http://{target}/")
            print(f"INFO  To retest from this computer: curl -v --connect-timeout 3 --max-time 8 {url}")
        print("INFO  Try the dashboard from a phone on the same Wi-Fi. If it opens there, check this computer's LAN or VPN access.")
        return 1
    return 0 if hostname else 1


def main(operation, config_file, command):
    path = Path(config_file).resolve()
    try:
        config = json.loads(path.read_text(encoding="utf-8-sig"))
        if not isinstance(config, dict):
            raise ValueError("Expected a JSON object")
        if operation == "refresh-ip":
            return refresh_ip(path, config, command)
        return doctor(config, command)
    except (OSError, ValueError, TypeError) as error:
        print(f"WARN  Could not {operation} using {path} ({error})")
        return 1


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
