import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/ride/battery_estimate.dart';

void main() {
  group('estimateBattery', () {
    test(
      'a 5 hour ride with the screen off finishes with battery to spare',
      () {
        // [BLUEPRINT] "A 5 hour ride should finish with battery to spare."
        final guess = estimateBattery(
          duration: const Duration(hours: 5),
          gps: true,
          screenOn: false,
          levelPercent: 100,
        );
        expect(guess.lowPercent, 20);
        expect(guess.highPercent, 55);
        expect(guess.mayRunOut, isFalse);
      },
    );

    test('the screen held on is what drains the phone', () {
      final off = estimateBattery(
        duration: const Duration(hours: 3),
        gps: true,
        screenOn: false,
      );
      final on = estimateBattery(
        duration: const Duration(hours: 3),
        gps: true,
        screenOn: true,
      );
      expect(off, (lowPercent: 10, highPercent: 35, mayRunOut: false));
      expect(on.lowPercent, greaterThan(off.highPercent));
      expect(
        estimateBattery(
          duration: const Duration(hours: 5),
          gps: true,
          screenOn: true,
        ).highPercent,
        greaterThan(100),
      );
    });

    test('a ride without GPS uses less', () {
      final timer = estimateBattery(
        duration: const Duration(hours: 3),
        gps: false,
        screenOn: false,
      );
      expect(timer.highPercent, lessThan(35));
    });

    test('warns when the high end would leave less than the reserve', () {
      BatteryGuess at(int level) => estimateBattery(
        duration: const Duration(hours: 3),
        gps: true,
        screenOn: false,
        levelPercent: level,
      );
      // Up to 35% for the ride, 20% kept back: 55% is just enough.
      expect(at(55).mayRunOut, isFalse);
      expect(at(54).mayRunOut, isTrue);
      expect(at(30).mayRunOut, isTrue);
      // With the level unknown it says nothing either way.
      expect(
        estimateBattery(
          duration: const Duration(hours: 3),
          gps: true,
          screenOn: false,
        ).mayRunOut,
        isFalse,
      );
    });

    test('the numbers are whole fives: it does not pretend to be exact', () {
      for (var minutes = 30; minutes <= 8 * 60; minutes += 17) {
        final guess = estimateBattery(
          duration: Duration(minutes: minutes),
          gps: true,
          screenOn: minutes.isEven,
        );
        expect(guess.lowPercent % 5, 0);
        expect(guess.highPercent % 5, 0);
        expect(guess.lowPercent, lessThan(guess.highPercent));
      }
    });
  });
}
