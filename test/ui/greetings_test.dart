import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/ui/settings/greetings.dart';

void main() {
  test('greeting follows the hour, custom text wins', () {
    DateTime at(int h) => DateTime(2026, 12, 3, h);
    expect(greetingFor(const {}, at(3)), 'Late night');
    expect(greetingFor(const {}, at(9)), 'Good morning');
    expect(greetingFor(const {}, at(13)), 'Good afternoon');
    expect(greetingFor(const {}, at(21)), 'Good evening');
    final mine = {DayPart.evening: 'Hey you'};
    expect(greetingFor(mine, at(21)), 'Hey you');
    expect(greetingFor(mine, at(9)), 'Good morning');
  });
}
