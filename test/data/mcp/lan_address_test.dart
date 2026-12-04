import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/data/mcp/lan_address.dart';

void main() {
  LanInterface nic(String name, List<String> addresses) =>
      (name: name, addresses: [for (final a in addresses) InternetAddress(a)]);

  test('prefers the Wi-Fi interface', () {
    expect(
      pickLanAddress([
        nic('rmnet_data0', ['10.120.4.7']),
        nic('wlan0', ['192.168.178.23']),
      ]),
      '192.168.178.23',
    );
  });

  test('skips loopback, link-local and IPv6 addresses', () {
    expect(
      pickLanAddress([
        nic('lo', ['127.0.0.1']),
        nic('wlan0', ['fe80::1', '169.254.3.3', '192.168.0.9']),
      ]),
      '192.168.0.9',
    );
  });

  test('falls back to a private address of another interface', () {
    expect(
      pickLanAddress([
        nic('rmnet0', ['100.70.1.2']),
        nic('eth0', ['10.0.0.5']),
      ]),
      '10.0.0.5',
    );
  });

  test('returns null without a usable address', () {
    expect(
      pickLanAddress([
        nic('lo', ['127.0.0.1']),
      ]),
      isNull,
    );
  });
}
