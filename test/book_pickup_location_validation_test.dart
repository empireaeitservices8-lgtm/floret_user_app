import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:floret_app/features/booking/viewmodel/booking_view_model.dart';
import 'package:floret_app/features/booking/screen/book_pickup_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('BookPickupScreen Location Details Validation Tests', () {
    testWidgets(
        'Empty fields show required error messages for all location fields and prevent navigation',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final vm = BookingViewModel();
      await tester.pumpWidget(
        MaterialApp(
          home: BookPickupScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      // Proceed past Contact Details step
      final nameFinder = find.byType(TextField).at(0);
      final phoneFinder = find.byType(TextField).at(1);
      await tester.enterText(nameFinder, 'John Doe');
      await tester.enterText(phoneFinder, '+919876543210');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Location Details'), findsOneWidget);
      expect(vm.currentStep, equals(1));

      // Switch to New Address tab
      await tester.tap(find.text('New Address'));
      await tester.pumpAndSettle();

      // Tap Continue without entering any location details
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Please fill all required location details correctly'),
          findsOneWidget);
      expect(find.text('Please enter pickup address'), findsOneWidget);
      expect(find.text('Please enter city'), findsOneWidget);
      expect(find.text('Please select state'), findsOneWidget);
      expect(find.text('Please select local body'), findsOneWidget);
      expect(find.text('Please select ward'), findsOneWidget);
      expect(find.text('Please enter zip / postal code'), findsOneWidget);
      expect(vm.currentStep, equals(1));
    });

    testWidgets('Pickup address validation checks minimum 3 characters',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final vm = BookingViewModel();
      await tester.pumpWidget(
        MaterialApp(
          home: BookPickupScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      // Contact step
      await tester.enterText(find.byType(TextField).at(0), 'John Doe');
      await tester.enterText(find.byType(TextField).at(1), '+919876543210');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      // New Address tab
      await tester.tap(find.text('New Address'));
      await tester.pumpAndSettle();

      // Enter less than 3 characters for address
      final addressFinder = find.widgetWithText(
          TextField, 'Enter street name & house number');
      await tester.enterText(addressFinder, 'AB');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Pickup address must be at least 3 characters'),
          findsOneWidget);

      // Enter valid address
      await tester.enterText(addressFinder, '123 Palm Street');
      await tester.pumpAndSettle();

      expect(find.text('Pickup address must be at least 3 characters'),
          findsNothing);
      expect(find.text('Please enter pickup address'), findsNothing);
    });

    testWidgets('City validation checks letters, spaces, and length 2-50',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final vm = BookingViewModel();
      await tester.pumpWidget(
        MaterialApp(
          home: BookPickupScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      // Contact step
      await tester.enterText(find.byType(TextField).at(0), 'John Doe');
      await tester.enterText(find.byType(TextField).at(1), '+919876543210');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      // New Address tab
      await tester.tap(find.text('New Address'));
      await tester.pumpAndSettle();

      final cityFinder = find.widgetWithText(TextField, 'Enter city');

      // Enter city with digits
      await tester.enterText(cityFinder, 'Kochi123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(find.text('City must contain only letters and spaces'),
          findsOneWidget);

      // Enter single character
      await tester.enterText(cityFinder, 'K');
      await tester.pumpAndSettle();
      expect(find.text('City must be between 2 and 50 characters'),
          findsOneWidget);

      // Enter valid city
      await tester.enterText(cityFinder, 'Thiruvananthapuram');
      await tester.pumpAndSettle();
      expect(find.text('City must contain only letters and spaces'), findsNothing);
      expect(find.text('City must be between 2 and 50 characters'), findsNothing);
      expect(find.text('Please enter city'), findsNothing);
    });

    testWidgets('State, District, Local Body, and Ward selection validations',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final vm = BookingViewModel();
      await tester.pumpWidget(
        MaterialApp(
          home: BookPickupScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      // Contact step
      await tester.enterText(find.byType(TextField).at(0), 'John Doe');
      await tester.enterText(find.byType(TextField).at(1), '+919876543210');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      // New Address tab
      await tester.tap(find.text('New Address'));
      await tester.pumpAndSettle();

      // Trigger validation
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Please select state'), findsOneWidget);
      expect(find.text('Please select local body'), findsOneWidget);
      expect(find.text('Please select ward'), findsOneWidget);

      // Select State
      await tester.tap(find.text('Select state'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kerala'));
      await tester.pumpAndSettle();
      expect(find.text('Please select state'), findsNothing);

      // Select Local Body
      await tester.tap(find.text('Select Local Body'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nedumangadu Municipality'));
      await tester.pumpAndSettle();
      expect(find.text('Please select local body'), findsNothing);

      // Select Ward
      await tester.tap(find.text('Select Ward'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 - KALLUVARAMBU'));
      await tester.pumpAndSettle();
      expect(find.text('Please select ward'), findsNothing);
    });

    testWidgets(
        'Zip code validation checks only digits and exactly 6 digits length',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final vm = BookingViewModel();
      await tester.pumpWidget(
        MaterialApp(
          home: BookPickupScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      // Contact step
      await tester.enterText(find.byType(TextField).at(0), 'John Doe');
      await tester.enterText(find.byType(TextField).at(1), '+919876543210');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      // New Address tab
      await tester.tap(find.text('New Address'));
      await tester.pumpAndSettle();

      final zipFinder = find.widgetWithText(TextField, 'Enter zip code');

      // Non-digits
      await tester.enterText(zipFinder, 'ABCDEF');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Zip code must contain only digits'), findsOneWidget);

      // 5 digits
      await tester.enterText(zipFinder, '69500');
      await tester.pumpAndSettle();
      expect(find.text('Please enter a valid 6-digit zip code'), findsOneWidget);

      // 7 digits
      await tester.enterText(zipFinder, '6950011');
      await tester.pumpAndSettle();
      expect(find.text('Please enter a valid 6-digit zip code'), findsOneWidget);

      // Valid 6 digits
      await tester.enterText(zipFinder, '695001');
      await tester.pumpAndSettle();
      expect(find.text('Please enter a valid 6-digit zip code'), findsNothing);
      expect(find.text('Zip code must contain only digits'), findsNothing);
      expect(find.text('Please enter zip / postal code'), findsNothing);
    });

    testWidgets('Valid location inputs allows navigating to Schedule step',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final vm = BookingViewModel();
      await tester.pumpWidget(
        MaterialApp(
          home: BookPickupScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      // Contact step
      await tester.enterText(find.byType(TextField).at(0), 'John Doe');
      await tester.enterText(find.byType(TextField).at(1), '+919876543210');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      // New Address tab
      await tester.tap(find.text('New Address'));
      await tester.pumpAndSettle();

      // Fill all 7 valid location details
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter street name & house number'),
        'TC 25/1234, MG Road',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter city'),
        'Thiruvananthapuram',
      );
      await tester.tap(find.text('Select state'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kerala'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Select Local Body'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nedumangadu Municipality'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Select Ward'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 - KALLUVARAMBU'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter zip code'),
        '695001',
      );
      await tester.pumpAndSettle();

      // Tap Continue
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(vm.currentStep, equals(2));
      expect(find.text('Schedule Pickup'), findsOneWidget);
    });
  });
}
