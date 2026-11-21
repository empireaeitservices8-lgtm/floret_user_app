import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:floret_app/features/booking/model/pickup_slot_model.dart';
import 'package:floret_app/features/booking/viewmodel/booking_view_model.dart';
import 'package:floret_app/features/booking/screen/book_pickup_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'registration_address': 'Sunset Blvd',
      'registration_city': 'Thiruvananthapuram',
      'registration_zip_code': '695001',
    });
  });

  group('Unallocated Pickup Dates Tests', () {
    test('PickupSlotModel parses admin API response with availability fields', () {
      final json = {
        "id": 52,
        "date": "2026-11-19",
        "time_slot": "10:00 AM - 12:00 AM",
        "max_pickups": 10,
        "current_pickups": 10,
        "is_available": true,
        "district": "Thiruvananthapuram",
        "local_body": "Nedumangadu Municipality",
        "is_slot_available": false
      };

      final slot = PickupSlotModel.fromJson(json);
      expect(slot.id, equals(52));
      expect(slot.date, equals('2026-11-19'));
      expect(slot.timeSlot, equals('10:00 AM - 12:00 AM'));
      expect(slot.maxPickups, equals(10));
      expect(slot.currentPickups, equals(10));
      expect(slot.isAvailable, isTrue);
      expect(slot.isSlotAvailable, isFalse);
      expect(slot.availableSpots, equals(0)); // 10 - 10 = 0
    });

    testWidgets(
        'When admin has not allocated pickup dates for local body, calendar dates are disabled and message is displayed',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final vm = BookingViewModel();
      await vm.loadSavedAddresses();
      // Select local body that has no allocated slots
      vm.setDistrictSelection('Thiruvananthapuram');
      vm.setLocalBodySelection('Nedumangadu Municipality');
      vm.proceedToLocation();
      vm.proceedToSchedule();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookPickupScreen(viewModel: vm),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify on Schedule step
      expect(find.text('Schedule Pickup'), findsOneWidget);
      expect(find.text('Select Pickup Date'), findsOneWidget);

      // Tap on Date Picker field
      await tester.tap(find.text('Select Pickup Date'));
      await tester.pumpAndSettle();

      // 1. Verify SnackBar displays the exact message
      const expectedMessage =
          'Pickup dates are not available for your local body yet. Please check again later.';
      expect(find.text(expectedMessage), findsAtLeastNWidgets(1));

      // 2. Verify DatePickerDialog is displayed
      final datePickerFinder = find.byType(DatePickerDialog);
      expect(datePickerFinder, findsOneWidget);

      // 3. Verify calendar dates are disabled (AbsorbPointer is active)
      final absorbPointerFinder = find.descendant(
        of: datePickerFinder,
        matching: find.byType(AbsorbPointer),
      );
      expect(absorbPointerFinder, findsOneWidget);
      final absorbPointer = tester.widget<AbsorbPointer>(absorbPointerFinder);
      expect(absorbPointer.absorbing, isTrue);

      // 4. Verify message inside the calendar dialog
      expect(find.byKey(const Key('calendar_no_dates_message')), findsOneWidget);

      // 5. Verify all days in DatePickerTheme have disabled color
      final themeWidget = tester.widget<Theme>(
        find
            .ancestor(
              of: datePickerFinder,
              matching: find.byType(Theme),
            )
            .first,
      );
      final datePickerTheme = themeWidget.data.datePickerTheme;
      expect(datePickerTheme.dayForegroundColor?.resolve({}),
          equals(const Color(0xFFCBD5E1)));

      // Tap Cancel to dismiss dialog
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // 6. Verify date remains unselected
      expect(find.text('Select Pickup Date'), findsOneWidget);

      // 7. Verify message displayed below the field
      expect(find.byKey(const Key('no_pickup_dates_message')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('no_pickup_dates_message')),
          matching: find.text(expectedMessage),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'When admin has allocated pickup dates, calendar allows selecting date normally',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final vm = BookingViewModel();
      await vm.loadSavedAddresses();
      // Select local body that has allocated slots
      vm.setDistrictSelection('Thiruvananthapuram');
      vm.setLocalBodySelection('Varkala Municipality');
      vm.proceedToLocation();
      vm.proceedToSchedule();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookPickupScreen(viewModel: vm),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on Date Picker field
      await tester.tap(find.text('Select Pickup Date'));
      await tester.pumpAndSettle();

      // Verify no disabled message banner in calendar
      expect(find.byKey(const Key('calendar_no_dates_message')), findsNothing);

      // Tap OK to pick date
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Verify selected date is displayed
      final now = DateTime.now();
      final expectedDateStr =
          '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
      expect(find.text(expectedDateStr), findsOneWidget);
    });
  });
}
