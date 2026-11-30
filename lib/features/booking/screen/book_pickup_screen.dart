import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:floret_app/helpers/sp_helper.dart';
import 'package:floret_app/services/api_client.dart';
import 'package:floret_app/services/api_endpoints.dart';
import 'package:floret_app/utils/sp_keys.dart' as sp_keys;
import '../viewmodel/booking_view_model.dart';
import '../repos/booking_repository.dart';
import '../model/pickup_slot_model.dart';
import 'receipt_ticket_screen.dart';
import '../../profile/model/order_model.dart';
import '../../map/screen/location_picker_map_screen.dart';
import '../../wallet/repos/wallet_repository.dart';
import '../../home/repos/home_repository.dart';
import '../../home/screen/bottom_navigation_screen.dart';

class BookPickupScreen extends StatefulWidget {
  static const String routeName = '/book_pickup';

  final BookingViewModel? viewModel;

  const BookPickupScreen({super.key, this.viewModel});

  @override
  State<BookPickupScreen> createState() => _BookPickupScreenState();
}

class _BookPickupScreenState extends State<BookPickupScreen> {
  late final BookingViewModel _viewModel;
  bool _internalViewModel = false;
  final BookingRepository _repo = BookingRepository();

  DateTime? _selectedDate;
  String _pickupDateText = '';
  String? _selectedTimeSlot;
  bool _noPickupDatesAvailable = false;
  bool _hasSubmittedContact = false;
  bool _hasSubmittedDate = false;
  bool _hasSubmittedLocation = false;
  final TextEditingController _landmarkController = TextEditingController();
  final TextEditingController _collectorNotesController =
      TextEditingController();
  bool _isConfirming = false;

  int _rewardPoints = 0;
  int _bagsEarned = 0;

  String? _getFullNameError(String raw) {
    final name = raw.trim();
    if (name.isEmpty) {
      return 'Please enter full name';
    }
    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(name)) {
      return 'Full name must contain only letters and spaces';
    }
    if (name.length < 3 || name.length > 50) {
      return 'Full name must be between 3 and 50 characters';
    }
    return null;
  }

  String? _getContactNumberError(String raw) {
    final phone = raw.trim();
    if (phone.isEmpty) {
      return 'Please enter contact number';
    }
    if (!phone.startsWith('+91')) {
      return 'Contact number must start with +91';
    }
    final digits = phone.substring(3);
    if (digits.isEmpty) {
      return 'Contact number must include 10 digits after +91';
    }
    if (!RegExp(r'^\d+$').hasMatch(digits)) {
      return 'Contact number must contain only digits after +91';
    }
    if (digits.length != 10) {
      return 'Contact number must be exactly 10 digits after +91';
    }
    if (!RegExp(r'^[6-9]').hasMatch(digits)) {
      return 'Contact number must start with 6, 7, 8, or 9';
    }
    return null;
  }

  String? _getPickupAddressError(String raw) {
    final addr = raw.trim();
    if (addr.isEmpty) {
      return 'Please enter pickup address';
    }
    if (addr.length < 3) {
      return 'Pickup address must be at least 3 characters';
    }
    return null;
  }

  String? _getCityError(String raw) {
    final city = raw.trim();
    if (city.isEmpty) {
      return 'Please enter city';
    }
    if (!RegExp(r'^[a-zA-Z\s.-]+$').hasMatch(city)) {
      return 'City must contain only letters and spaces';
    }
    if (city.length < 2 || city.length > 50) {
      return 'City must be between 2 and 50 characters';
    }
    return null;
  }

  String? _getStateError(String? state) {
    if (state == null || state.trim().isEmpty) {
      return 'Please select state';
    }
    return null;
  }

  String? _getDistrictError(String? district) {
    if (district == null || district.trim().isEmpty) {
      return 'Please select district';
    }
    return null;
  }

  String? _getLocalBodyError(String? localBody) {
    if (localBody == null || localBody.trim().isEmpty) {
      return 'Please select local body';
    }
    return null;
  }

  String? _getWardError(String? ward) {
    if (ward == null || ward.trim().isEmpty) {
      return 'Please select ward';
    }
    return null;
  }

  String? _getZipCodeError(String raw) {
    final zip = raw.trim().replaceAll(' ', '');
    if (zip.isEmpty) {
      return 'Please enter zip / postal code';
    }
    if (!RegExp(r'^\d+$').hasMatch(zip)) {
      return 'Zip code must contain only digits';
    }
    if (zip.length != 6) {
      return 'Please enter a valid 6-digit zip code';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = null;
    _pickupDateText = '';
    _noPickupDatesAvailable = false;
    _hasSubmittedContact = false;
    _hasSubmittedDate = false;
    _hasSubmittedLocation = false;
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      _viewModel = BookingViewModel();
      _internalViewModel = true;
    }
    _viewModel.setDistrictSelection('Thiruvananthapuram');
    _viewModel.loadSavedAddresses();
    _loadRewardData();
    _repo.fetchDistricts(state: 'kerala');
  }

  Future<void> _loadRewardData() async {
    try {
      final cachedPoints = await SpHelper.getString('eco_reward_points');
      final cachedBags = await SpHelper.getString('eco_bags_earned');
      if (mounted) {
        setState(() {
          if (cachedPoints != null && int.tryParse(cachedPoints) != null) {
            _rewardPoints = int.parse(cachedPoints);
          }
          if (cachedBags != null && int.tryParse(cachedBags) != null) {
            _bagsEarned = int.parse(cachedBags);
          }
        });
      }

      if (Platform.environment.containsKey('FLUTTER_TEST')) return;

      final model = await HomeRepository().fetchRewardPoints();
      await SpHelper.saveString(
          'eco_reward_points', model.availablePoints.toString());
      if (mounted) {
        setState(() {
          _rewardPoints = model.availablePoints;
        });
      }

      final txResp = await HomeRepository().fetchRewardPointsTransactions();
      if (txResp.transactions.isNotEmpty) {
        final bagCount = txResp.transactions
            .where((t) =>
                t.title.toLowerCase().contains('bag') ||
                (t.type == 'redeemed' && t.points == 7))
            .length;
        if (bagCount > _bagsEarned) {
          _bagsEarned = bagCount;
          await SpHelper.saveString('eco_bags_earned', _bagsEarned.toString());
          if (mounted) {
            setState(() {});
          }
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _landmarkController.dispose();
    _collectorNotesController.dispose();
    if (_internalViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  String _formatLongDate(DateTime d) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final dayName = days[d.weekday - 1];
    final dayNum = d.day.toString().padLeft(2, '0');
    final monthName = months[d.month - 1];
    return '$dayName, $dayNum $monthName ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _viewModel,
      child: Scaffold(
        backgroundColor: const Color(0xFFFBFBFD),
        body: SafeArea(
          child: Consumer<BookingViewModel>(
            builder: (context, vm, child) {
              return Column(
                children: [
                  // Top Stepper Header
                  _buildTopHeader(context, vm),

                  // Main Content based on step
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      child: vm.currentStep == 0
                          ? _buildContactStep(context, vm)
                          : vm.currentStep == 1
                              ? _buildLocationStep(context, vm)
                              : _buildScheduleStep(context, vm),
                    ),
                  ),

                  // Bottom Action Buttons
                  _buildBottomBar(context, vm),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // Top Bar & Stepper matching Images 3, 4, 5
  Widget _buildTopHeader(BuildContext context, BookingViewModel vm) {
    var size = MediaQuery.of(context).size.width;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Row with Back Button and Title
          Row(
            children: [
              GestureDetector(
                onTap: () {
                  if (vm.currentStep > 0) {
                    vm.goBackStep();
                  } else {
                    Navigator.pop(context);
                  }
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 1,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.chevron_left_rounded,
                      color: Color(0xFF1E242F),
                      size: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Book Pickup',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E242F),
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Horizontal Stepper Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Step 1: Contact (always has checkmark in dark circle as per Image 3)
              _buildStepIndicator(
                label: 'Contact',
                isCompleted: true,
                stepNumber: '1',
                isActive: vm.currentStep == 0,
              ),

              // Divider
              Container(
                width: 18,
                height: 1.5,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: const Color(0xFFE2E8F0),
              ),

              // Step 2: Location (has tick mark when on or past Location step as per Image 4)
              _buildStepIndicator(
                label: 'Location',
                isCompleted: vm.currentStep >= 1,
                stepNumber: '2',
                isActive: vm.currentStep == 1,
              ),

              // Divider
              Container(
                width: 18,
                height: 1.5,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: const Color(0xFFE2E8F0),
              ),

              // Step 3: Schedule (has tick mark when on Schedule step as per Image 5)
              _buildStepIndicator(
                label: 'Schedule',
                isCompleted: vm.currentStep >= 2,
                stepNumber: '3',
                isActive: vm.currentStep == 2,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Individual Step item in Stepper
  Widget _buildStepIndicator({
    required String label,
    required bool isCompleted,
    required String stepNumber,
    required bool isActive,
  }) {
    final bool showTick = isCompleted;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: showTick || isActive
                ? const Color(0xFF182236)
                : const Color(0xFFF1F5F9),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: showTick
                ? const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 16,
                  )
                : Text(
                    stepNumber,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isActive ? Colors.white : const Color(0xFF94A3B8),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive ? const Color(0xFF1E242F) : const Color(0xFF94A3B8),
          ),
        ),
      ],
    );
  }

  // ================= STEP 0: CONTACT DETAILS (Image 3) =================
  Widget _buildContactStep(BuildContext context, BookingViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        const Text(
          'Contact Details',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1E242F),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 20),

        // Full Name
        _buildFieldLabel('Full Name'),
        const SizedBox(height: 8),
        _buildTextField(
          controller: vm.fullNameController,
          hintText: 'Enter full name',
          prefixIcon: Icons.person_outline_rounded,
          hasError: _hasSubmittedContact &&
              _getFullNameError(vm.fullNameController.text) != null,
          errorText: _hasSubmittedContact
              ? _getFullNameError(vm.fullNameController.text)
              : null,
          onChanged: (_) {
            if (_hasSubmittedContact) setState(() {});
          },
        ),
        const SizedBox(height: 20),

        // Contact Number
        _buildFieldLabel('Contact Number'),
        const SizedBox(height: 8),
        _buildTextField(
          controller: vm.contactNumberController,
          hintText: 'Enter contact number',
          prefixIcon: Icons.smartphone_rounded,
          keyboardType: TextInputType.phone,
          hasError: _hasSubmittedContact &&
              _getContactNumberError(vm.contactNumberController.text) != null,
          errorText: _hasSubmittedContact
              ? _getContactNumberError(vm.contactNumberController.text)
              : null,
          onChanged: (_) {
            if (_hasSubmittedContact) setState(() {});
          },
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Future<void> _handleOutOfServiceLocation() async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Service is not available in your location',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 3),
      ),
    );

    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;

    Navigator.of(context).pushNamedAndRemoveUntil(
      BottomNavigationScreen.routeName,
      (route) => false,
    );
  }

  Future<void> _openMapLocationPicker(BookingViewModel vm) async {
    final result = await Navigator.push<SelectedLocationResult>(
      context,
      MaterialPageRoute(
        builder: (context) => const LocationPickerMapScreen(
          confirmButtonText: 'Confirm & Save Address',
          checkServiceAvailability: true,
        ),
      ),
    );

    if (result == null || !mounted) return;

    if (result.isOutOfService ||
        isLocationOutOfService(
          latitude: result.latitude,
          longitude: result.longitude,
          district: result.district,
          city: result.city,
          localBody: result.localBody,
          state: result.state,
          fullAddress: result.fullAddress,
          zipCode: result.zipCode,
        )) {
      await _handleOutOfServiceLocation();
      return;
    }

    vm.setMapLocation(
      address: result.street.isNotEmpty ? result.street : result.fullAddress,
      city: result.city,
      state: result.state,
      district: result.district,
      localBody: result.localBody,
      ward: result.ward,
      zipCode: result.zipCode,
      lat: result.latitude,
      lng: result.longitude,
    );
    if (vm.saveToProfile) {
      await vm.saveCurrentAddressToProfile();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Address selected from map successfully!'),
        backgroundColor: Color(0xFF16A34A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ================= STEP 1: LOCATION DETAILS (Images 4 & 5) =================
  Widget _buildLocationStep(BuildContext context, BookingViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        const Text(
          'Location Details',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1E242F),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 16),

        // Segmented Tabs: Saved Addresses vs New Address
        Container(
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              // Saved Addresses Tab
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    vm.setAddressTab(0);
                    if (vm.savedAddresses.isEmpty) {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'no saved adress found.please add a new address',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          backgroundColor: Color(0xFF1E242F),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 3),
                        ),
                      );
                    }
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    decoration: BoxDecoration(
                      color: vm.selectedAddressTab == 0
                          ? Colors.white
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: vm.selectedAddressTab == 0
                          ? [
                              BoxShadow(
                                color: const Color(0xFF0F172A)
                                    .withValues(alpha: 0.05),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Saved Addresses',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: vm.selectedAddressTab == 0
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: vm.selectedAddressTab == 0
                            ? const Color(0xFF1E242F)
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ),
                ),
              ),

              // New Address Tab
              Expanded(
                child: GestureDetector(
                  onTap: () => vm.setAddressTab(1),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    decoration: BoxDecoration(
                      color: vm.selectedAddressTab == 1
                          ? Colors.white
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: vm.selectedAddressTab == 1
                          ? [
                              BoxShadow(
                                color: const Color(0xFF0F172A)
                                    .withValues(alpha: 0.05),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'New Address',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: vm.selectedAddressTab == 1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: vm.selectedAddressTab == 1
                            ? const Color(0xFF1E242F)
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        if (vm.selectedAddressTab == 0)
          _buildSavedAddressesTab(context, vm)
        else
          _buildNewAddressTab(context, vm),
      ],
    );
  }

  Widget _buildSavedAddressesTab(BuildContext context, BookingViewModel vm) {
    if (vm.savedAddresses.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.location_off_outlined,
              size: 44,
              color: Color(0xFF94A3B8),
            ),
            const SizedBox(height: 12),
            const Text(
              'No Saved Addresses Found',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E242F),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Add a new address to quickly reuse it here',
              style: TextStyle(
                fontSize: 12.5,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => vm.setAddressTab(1),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E242F),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Add New Address'),
            ),
          ],
        ),
      );
    }

    final selectedAddress = vm.selectedSavedAddress ?? vm.savedAddresses.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Horizontal list of saved address cards matching image
        SizedBox(
          height: 118,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: vm.savedAddresses.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final address = vm.savedAddresses[index];
              final isSelected = selectedAddress.id == address.id;

              final isHome = address.type.trim().toLowerCase() == 'home';
              final IconData icon = isHome ? Icons.home : Icons.location_on;

              String title;
              if (isHome) {
                title = address.isDefault ? 'Home (Default)' : 'Home';
              } else if (address.type.trim().toLowerCase() == 'work') {
                title = address.isDefault ? 'Work (Default)' : 'Work';
              } else if (address.type.trim().startsWith('Address #')) {
                title = address.type.trim();
              } else if (address.type.trim().isNotEmpty &&
                  address.type.trim().toLowerCase() != 'other') {
                title = address.isDefault
                    ? '${address.type} (Default)'
                    : address.type;
              } else {
                title = 'Address #${address.id}';
              }

              final parts = <String>[];
              if (address.city.isNotEmpty) parts.add(address.city);
              if (address.state != null && address.state!.isNotEmpty) {
                parts.add(address.state!);
              }
              final locationSubtitle = parts.isNotEmpty
                  ? '${parts.join(', ')} - ${address.pincode}'
                  : address.pincode;

              return GestureDetector(
                onTap: () => vm.selectSavedAddress(address),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 220,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF182236)
                          : const Color(0xFFE2E8F0),
                      width: isSelected ? 1.8 : 1.2,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: const Color(0xFF0F172A)
                                  .withValues(alpha: 0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Icon(
                            icon,
                            size: 19,
                            color: isSelected
                                ? const Color(0xFF182236)
                                : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E242F),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        address.addressLine,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF64748B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        locationSubtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF94A3B8),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 22),

        // Selected Destination Container (exact match to image)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFE2E8F0),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Selected Destination',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 8),
              const Divider(
                color: Color(0xFF94A3B8),
                height: 1,
                thickness: 0.8,
              ),
              const SizedBox(height: 12),
              Text(
                selectedAddress.addressLine,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E242F),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${selectedAddress.city}, ${selectedAddress.district != null && selectedAddress.district!.isNotEmpty ? selectedAddress.district! : selectedAddress.city},\n${selectedAddress.state ?? "Kerala"} - ${selectedAddress.pincode}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF64748B),
                  height: 1.4,
                ),
              ),
              if (selectedAddress.localBody != null &&
                  selectedAddress.localBody!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Local Body: ${selectedAddress.localBody}${selectedAddress.ward != null && selectedAddress.ward!.isNotEmpty ? " (Ward: ${selectedAddress.ward})" : ""}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF94A3B8),
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildNewAddressTab(BuildContext context, BookingViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Locate on Map Card
        GestureDetector(
          onTap: () => _openMapLocationPicker(vm),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.map_outlined,
                      color: Color(0xFF182236),
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Locate on Map',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E242F),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Choose location precisely on live map',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF1E242F),
                  size: 22,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Pickup Address
        _buildFieldLabel('Pickup Address'),
        const SizedBox(height: 8),
        _buildTextField(
          controller: vm.pickupAddressController,
          hintText: 'Enter street name & house number',
          prefixIcon: Icons.home_work_outlined,
          hasError: _hasSubmittedLocation &&
              _getPickupAddressError(vm.pickupAddressController.text) != null,
          errorText: _hasSubmittedLocation
              ? _getPickupAddressError(vm.pickupAddressController.text)
              : null,
          onChanged: (_) {
            if (_hasSubmittedLocation) setState(() {});
          },
        ),
        const SizedBox(height: 18),

        // City
        _buildFieldLabel('City'),
        const SizedBox(height: 8),
        _buildTextField(
          controller: vm.cityController,
          hintText: 'Enter city',
          prefixIcon: Icons.location_city_outlined,
          hasError: _hasSubmittedLocation &&
              _getCityError(vm.cityController.text) != null,
          errorText: _hasSubmittedLocation
              ? _getCityError(vm.cityController.text)
              : null,
          onChanged: (_) {
            if (_hasSubmittedLocation) setState(() {});
          },
        ),
        const SizedBox(height: 18),

        // State Dropdown
        _buildFieldLabel('State'),
        const SizedBox(height: 8),
        _buildDropdownSelector(
          currentValue: vm.selectedState,
          hint: 'Select state',
          hasError: _hasSubmittedLocation &&
              _getStateError(vm.selectedState) != null,
          errorText: _hasSubmittedLocation
              ? _getStateError(vm.selectedState)
              : null,
          onTap: () => _showSelectionSheet(
            title: 'Select State',
            items: _repo.getAvailableStates(),
            onSelect: (state) {
              vm.setStateSelection(state);
              _repo.fetchDistricts(state: state);
              if (_hasSubmittedLocation) setState(() {});
            },
          ),
        ),
        const SizedBox(height: 18),

        // District Dropdown
        _buildFieldLabel('District', isRequired: false),
        const SizedBox(height: 8),
        _buildDropdownSelector(
          currentValue: vm.selectedDistrict ?? 'Thiruvananthapuram',
          hint: 'Select district',
          hasError: _hasSubmittedLocation &&
              _getDistrictError(vm.selectedDistrict) != null,
          errorText: _hasSubmittedLocation
              ? _getDistrictError(vm.selectedDistrict)
              : null,
          onTap: () {
            _showSelectionSheet(
              title: 'Select District',
              items: const ['Thiruvananthapuram'],
              onSelect: (district) {
                vm.setDistrictSelection('Thiruvananthapuram');
                if (_hasSubmittedLocation) setState(() {});
              },
            );
          },
        ),
        const SizedBox(height: 18),

        // Local Body Dropdown
        _buildFieldLabel('Local Body', isRequired: false),
        const SizedBox(height: 8),
        _buildDropdownSelector(
          currentValue: vm.selectedLocalBody,
          hint: (vm.selectedDistrict ?? 'Thiruvananthapuram').isEmpty
              ? 'Select District first'
              : 'Select Local Body',
          hasError: _hasSubmittedLocation &&
              _getLocalBodyError(vm.selectedLocalBody) != null,
          errorText: _hasSubmittedLocation
              ? _getLocalBodyError(vm.selectedLocalBody)
              : null,
          onTap: () {
            _showSelectionSheet(
              title: 'Select Local Body',
              items: _repo
                  .getLocalBodies(vm.selectedDistrict ?? 'Thiruvananthapuram'),
              onSelect: (lb) {
                vm.setLocalBodySelection(lb);
                if (_hasSubmittedLocation) setState(() {});
                setState(() {
                  _noPickupDatesAvailable = false;
                  _selectedDate = null;
                  _pickupDateText = '';
                });
              },
            );
          },
        ),
        const SizedBox(height: 18),

        // Ward (Optional) Dropdown
        _buildFieldLabel('Ward (Optional)', isRequired: false),
        const SizedBox(height: 8),
        _buildDropdownSelector(
          currentValue: vm.selectedWard,
          hint: vm.selectedLocalBody == null
              ? 'Select Local Body first'
              : 'Select Ward',
          hasError: _hasSubmittedLocation &&
              _getWardError(vm.selectedWard) != null,
          errorText: _hasSubmittedLocation
              ? _getWardError(vm.selectedWard)
              : null,
          onTap: () {
            if (vm.selectedLocalBody == null ||
                vm.selectedLocalBody!.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please select local body first'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }
            _showWardSelectionSheet(vm);
          },
        ),
        const SizedBox(height: 18),

        // Zip / Postal Code
        _buildFieldLabel('Zip / Postal Code'),
        const SizedBox(height: 8),
        _buildTextField(
          controller: vm.zipCodeController,
          hintText: 'Enter zip code',
          prefixIcon: Icons.markunread_mailbox_outlined,
          keyboardType: TextInputType.number,
          hasError: _hasSubmittedLocation &&
              _getZipCodeError(vm.zipCodeController.text) != null,
          errorText: _hasSubmittedLocation
              ? _getZipCodeError(vm.zipCodeController.text)
              : null,
          onChanged: (_) {
            if (_hasSubmittedLocation) setState(() {});
          },
        ),
        const SizedBox(height: 22),

        // Save this address to my profile toggle (Image 5)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _handleSaveAddressToProfile(vm),
                behavior: HitTestBehavior.opaque,
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Save this address to my profile',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E242F),
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Allows you to quickly reuse this address for future bookings',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () => _handleSaveAddressToProfile(vm),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 48,
                height: 28,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color:
                      vm.saveToProfile ? const Color(0xFF8D9BAE) : Colors.white,
                  border: Border.all(
                    color: vm.saveToProfile
                        ? const Color(0xFF8D9BAE)
                        : const Color(0xFFE2E8F0),
                    width: 1.5,
                  ),
                ),
                alignment: vm.saveToProfile
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: vm.saveToProfile
                        ? const Color(0xFF182236)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Explicit Save Address Button
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton.icon(
            onPressed: () =>
                _handleSaveAddressToProfile(vm, explicitButton: true),
            icon: const Icon(Icons.bookmark_add_outlined,
                size: 18, color: Color(0xFF182236)),
            label: const Text(
              'Save Address',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF182236),
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              backgroundColor: const Color(0xFFF8FAFC),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Future<void> _handleSaveAddressToProfile(BookingViewModel vm,
      {bool explicitButton = false}) async {
    final addr = vm.pickupAddressController.text.trim();
    final city = vm.cityController.text.trim();

    if (addr.isEmpty || city.isEmpty) {
      if (explicitButton) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter pickup address and city to save'),
            backgroundColor: Color(0xFFE05368),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        vm.setSaveToProfile(!vm.saveToProfile);
      }
      return;
    }

    if (!explicitButton && !vm.saveToProfile) {
      vm.setSaveToProfile(true);
    }

    final saved = await vm.saveCurrentAddressToProfile();
    if (saved != null && mounted) {
      vm.setSaveToProfile(true);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Address saved to profile successfully!'),
          backgroundColor: Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  // ================= STEP 2: SCHEDULE DETAILS =================
  Widget _buildScheduleStep(BuildContext context, BookingViewModel vm) {
    final selectedCategories =
        vm.categories.where((c) => c.isSelected).toList();
    final itemsText = selectedCategories.isNotEmpty
        ? selectedCategories
            .map((c) =>
                c.id == 'sanitary' ? 'Sanitary waste' : c.title.toLowerCase())
            .join(', ')
        : 'Sanitary waste';

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final bool isDateInvalid = _hasSubmittedDate &&
        (_selectedDate == null || _selectedDate!.isBefore(today));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Error / Alert banner matching Image (shown when date is not yet selected or before today)
        if (_selectedDate == null || _selectedDate!.isBefore(today)) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFFDE8E8),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0x80FCA5A5),
                width: 1,
              ),
            ),
            child: Row(
              children: const [
                Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFE05368),
                  size: 22,
                ),
                SizedBox(width: 12),
                Text(
                  'Please select Pickup Date',
                  style: TextStyle(
                    color: Color(0xFFE05368),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Section Title: Schedule Pickup
        const Text(
          'Schedule Pickup',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1E242F),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 18),

        // Pickup Date *
        RichText(
          text: const TextSpan(
            text: 'Pickup Date ',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E242F),
            ),
            children: [
              TextSpan(
                text: '*',
                style: TextStyle(
                  color: Color(0xFFE05368),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Date Picker field
        GestureDetector(
          onTap: () async {
            // Call available-pickup-slots API
            List<PickupSlotModel> slots = [];
            final selectedLocalBody = _viewModel.selectedLocalBody ?? '';
            try {
              final resp = await _repo.fetchAvailablePickupSlots(
                district: _viewModel.selectedDistrict,
                localBody: selectedLocalBody,
              );
              slots = resp.slots;
            } catch (e) {
              debugPrint('[BookPickupScreen] Error fetching pickup slots: $e');
            }

            if (!mounted || !context.mounted) return;

            final pickerNow = DateTime.now();
            final pickerToday =
                DateTime(pickerNow.year, pickerNow.month, pickerNow.day);

            // Filter slots allocated for the selected local body if specified
            final localBodySlots = slots.where((slot) {
              if (selectedLocalBody.trim().isNotEmpty &&
                  slot.localBody.trim().isNotEmpty) {
                final sLb = slot.localBody
                    .toLowerCase()
                    .replaceAll(RegExp(r'\s+'), ' ')
                    .trim();
                final userLb = selectedLocalBody
                    .toLowerCase()
                    .replaceAll(RegExp(r'\s+'), ' ')
                    .trim();
                return sLb == userLb ||
                    sLb.contains(userLb) ||
                    userLb.contains(sLb);
              }
              return true;
            }).toList();

            final availableDates = <DateTime>{};
            for (final slot in localBodySlots) {
              if (slot.availableSpots > 0 &&
                  slot.isAvailable &&
                  slot.isSlotAvailable) {
                final pd = slot.parsedDate;
                if (pd != null) {
                  availableDates.add(DateTime(pd.year, pd.month, pd.day));
                }
              }
            }

            final validFutureDates = availableDates
                .where((d) => !d.isBefore(pickerToday))
                .toList()
              ..sort();

            final bool noDatesAllocated = validFutureDates.isEmpty;

            if (noDatesAllocated) {
              setState(() {
                _noPickupDatesAvailable = true;
                _selectedDate = null;
                _pickupDateText = '';
              });

              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Pickup dates are not available for your local body yet. Please check again later.',
                  ),
                  backgroundColor: Color(0xFF1E242F),
                  behavior: SnackBarBehavior.floating,
                  duration: Duration(seconds: 4),
                ),
              );
            } else {
              setState(() {
                _noPickupDatesAvailable = false;
              });
            }

            DateTime initial;
            if (_selectedDate != null &&
                !_selectedDate!.isBefore(pickerToday) &&
                (validFutureDates.isEmpty ||
                    validFutureDates.contains(_selectedDate!))) {
              initial = _selectedDate!;
            } else if (validFutureDates.isNotEmpty) {
              initial = validFutureDates.first;
            } else {
              initial = pickerToday;
            }

            final picked = await showDatePicker(
              context: context,
              initialDate: initial,
              firstDate: pickerToday,
              lastDate: DateTime(2035),
              selectableDayPredicate: noDatesAllocated
                  ? null
                  : (validFutureDates.isNotEmpty
                      ? (DateTime day) {
                          final d = DateTime(day.year, day.month, day.day);
                          if (d.isBefore(pickerToday)) return false;
                          return validFutureDates.contains(d);
                        }
                      : null),
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: const ColorScheme.light(
                      primary: Color(0xFF182236),
                      onPrimary: Colors.white,
                      onSurface: Color(0xFF1E242F),
                    ),
                    datePickerTheme: DatePickerThemeData(
                      headerBackgroundColor: const Color(0xFF182236),
                      headerForegroundColor: Colors.white,
                      todayForegroundColor:
                          WidgetStateProperty.resolveWith((states) {
                        if (noDatesAllocated) {
                          return const Color(0xFFCBD5E1);
                        }
                        if (states.contains(WidgetState.selected)) {
                          return Colors.white;
                        }
                        return const Color(0xFF182236);
                      }),
                      todayBackgroundColor:
                          WidgetStateProperty.resolveWith((states) {
                        if (noDatesAllocated) {
                          return null;
                        }
                        if (states.contains(WidgetState.selected)) {
                          return const Color(0xFF182236);
                        }
                        return const Color(0xFFF1F5F9);
                      }),
                      dayForegroundColor:
                          WidgetStateProperty.resolveWith((states) {
                        if (noDatesAllocated ||
                            states.contains(WidgetState.disabled)) {
                          return const Color(0xFFCBD5E1);
                        }
                        if (states.contains(WidgetState.selected)) {
                          return Colors.white;
                        }
                        return const Color(0xFF182236);
                      }),
                      dayBackgroundColor:
                          WidgetStateProperty.resolveWith((states) {
                        if (noDatesAllocated ||
                            states.contains(WidgetState.disabled)) {
                          return null;
                        }
                        if (states.contains(WidgetState.selected)) {
                          return const Color(0xFF182236);
                        }
                        if (!states.contains(WidgetState.disabled)) {
                          return const Color(0xFFF1F5F9);
                        }
                        return null;
                      }),
                      dayShape: WidgetStateProperty.resolveWith((states) {
                        if (noDatesAllocated ||
                            states.contains(WidgetState.disabled)) {
                          return const CircleBorder();
                        }
                        if (states.contains(WidgetState.selected)) {
                          return const CircleBorder(
                            side: BorderSide(
                              color: Color(0xFF182236),
                              width: 1.8,
                            ),
                          );
                        }
                        if (!states.contains(WidgetState.disabled)) {
                          return const CircleBorder(
                            side: BorderSide(
                              color: Color(0xFF182236),
                              width: 1.5,
                            ),
                          );
                        }
                        return const CircleBorder();
                      }),
                      todayBorder: BorderSide(
                        color: noDatesAllocated
                            ? Colors.transparent
                            : const Color(0xFF182236),
                        width: 1.5,
                      ),
                      dayStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  child: noDatesAllocated
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: const Color(0xFFFECACA)),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.info_outline,
                                      color: Color(0xFFE05368), size: 20),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Pickup dates are not available for your local body yet. Please check again later.',
                                      key: Key('calendar_no_dates_message'),
                                      style: TextStyle(
                                        color: Color(0xFFE05368),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AbsorbPointer(
                              absorbing: true,
                              child: child!,
                            ),
                          ],
                        )
                      : child!,
                );
              },
            );

            if (noDatesAllocated) {
              setState(() {
                _noPickupDatesAvailable = true;
                _selectedDate = null;
                _pickupDateText = '';
              });
              return;
            }

            if (picked != null) {
              final matchingSlot = slots.cast<PickupSlotModel?>().firstWhere(
                (s) {
                  final pd = s?.parsedDate;
                  return pd != null &&
                      pd.year == picked.year &&
                      pd.month == picked.month &&
                      pd.day == picked.day;
                },
                orElse: () => null,
              );

              setState(() {
                _selectedDate = picked;
                final d = picked.day.toString().padLeft(2, '0');
                final m = picked.month.toString().padLeft(2, '0');
                final y = picked.year.toString();
                _pickupDateText = '$d-$m-$y';
                _hasSubmittedDate = false;
                _noPickupDatesAvailable = false;
                if (matchingSlot != null && matchingSlot.timeSlot.isNotEmpty) {
                  _selectedTimeSlot = matchingSlot.timeSlot;
                }
              });
            }
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: double.infinity,
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: (_noPickupDatesAvailable || isDateInvalid)
                    ? const Color(0xFFE05368)
                    : const Color(0xFF182236),
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  color: Color(0xFF94A3B8),
                  size: 22,
                ),
                const SizedBox(width: 14),
                Text(
                  _pickupDateText.isNotEmpty
                      ? _pickupDateText
                      : 'Select Pickup Date',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: _pickupDateText.isNotEmpty
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: _pickupDateText.isNotEmpty
                        ? const Color(0xFF182236)
                        : const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_noPickupDatesAvailable) ...[
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text(
              'Pickup dates are not available for your local body yet. Please check again later.',
              key: Key('no_pickup_dates_message'),
              style: TextStyle(
                color: Color(0xFFE05368),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ] else if (isDateInvalid) ...[
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text(
              'Please select a valid pickup date',
              style: TextStyle(
                color: Color(0xFFE05368),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),

        // Landmark (Optional)

        Text(
          'Landmark (Optional)',
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E242F),
          ),
        ),

        const SizedBox(height: 8),
        _buildTextField(
          controller: _landmarkController,
          hintText: 'Enter nearby landmark',
          prefixIcon: Icons.location_on_outlined,
        ),
        const SizedBox(height: 18),

        // Collector Notes (Optional)

        Text(
          'Collector Notes (Optional)',
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E242F),
          ),
        ),
        const SizedBox(height: 8),
        _buildNotesField(
          controller: _collectorNotesController,
          hintText: 'Any special instructions for the collector',
          prefixIcon: Icons.sticky_note_2_outlined,
        ),
        const SizedBox(height: 18),

        // Floret Rewards Card
        _buildFloretRewardsCard(),

        const SizedBox(height: 18),

        // Booking Summary Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFF1F5F9),
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Booking Summary',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E242F),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 1.2,
                color: const Color(0xFF1E242F),
                margin: const EdgeInsets.only(bottom: 12),
              ),
              RichText(
                text: TextSpan(
                  text: 'Items: ',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                  children: [
                    TextSpan(
                      text: itemsText,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF1E242F),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // Floret Rewards Card matching design
  Widget _buildFloretRewardsCard() {
    final canRedeem = _rewardPoints >= 7;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFED7AA),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  color: Color(0xFFE65100),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(
                    Icons.star_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Floret Rewards',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E242F),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Points Balance: $_rewardPoints pts',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bags Earned: $_bagsEarned bags',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _onRedeemBagTapped,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shopping_bag_rounded,
                        size: 13,
                        color: canRedeem
                            ? const Color(0xFF475569)
                            : const Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'REDEEM BAG (7 PTS)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: canRedeem
                              ? const Color(0xFF1E293B)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onRedeemBagTapped() {
    if (_rewardPoints < 7) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFEF4444),
          duration: Duration(seconds: 2),
          content: Text(
            'Insufficient points! You need at least 7 points to redeem a bag.',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          'Redeem Floret Bag',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E242F),
          ),
        ),
        content: const Text(
          'Redeem 1 Floret Reusable Bag for 7 reward points?',
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF475569),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() {
                _rewardPoints -= 7;
                _bagsEarned += 1;
              });
              await SpHelper.saveString(
                  'eco_reward_points', _rewardPoints.toString());
              await SpHelper.saveString(
                  'eco_bags_earned', _bagsEarned.toString());
              try {
                await WalletRepository().redeemRewards(7);
              } catch (_) {}
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: Color(0xFF10B981),
                    content: Text(
                      'Successfully redeemed 1 Floret Reusable Bag!',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                );
              }
            },
            child: const Text(
              'Confirm',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Bottom action bar
  Widget _buildBottomBar(BuildContext context, BookingViewModel vm) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Row(
        children: [
          // Back button on Step 1 & 2
          if (vm.currentStep > 0) ...[
            GestureDetector(
              onTap: () => vm.goBackStep(),
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFE2E8F0),
                    width: 1.2,
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: Color(0xFF1E242F),
                    size: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],

          // Main Continue Button
          Expanded(
            child: SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _isConfirming
                    ? null
                    : () async {
                        if (vm.currentStep == 0) {
                          final nameError =
                              _getFullNameError(vm.fullNameController.text);
                          final phoneError = _getContactNumberError(
                              vm.contactNumberController.text);
                          if (nameError != null || phoneError != null) {
                            setState(() {
                              _hasSubmittedContact = true;
                            });
                            return;
                          }
                          vm.proceedToLocation();
                        } else if (vm.currentStep == 1) {
                          if (vm.selectedAddressTab == 0) {
                            if (vm.selectedSavedAddress == null &&
                                vm.savedAddresses.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'Please add a new address to continue'),
                                  backgroundColor: Color(0xFFE05368),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              return;
                            }
                            final selectedAddress = vm.selectedSavedAddress ??
                                (vm.savedAddresses.isNotEmpty
                                    ? vm.savedAddresses.first
                                    : null);
                            if (selectedAddress != null) {
                              vm.selectSavedAddress(selectedAddress);
                            }
                            vm.proceedToSchedule();
                            return;
                          }

                          final addressError = _getPickupAddressError(
                              vm.pickupAddressController.text);
                          final cityError =
                              _getCityError(vm.cityController.text);
                          final stateError =
                              _getStateError(vm.selectedState);
                          final districtError =
                              _getDistrictError(vm.selectedDistrict);
                          final localBodyError =
                              _getLocalBodyError(vm.selectedLocalBody);
                          final wardError =
                              _getWardError(vm.selectedWard);
                          final zipError =
                              _getZipCodeError(vm.zipCodeController.text);

                          if (addressError != null ||
                              cityError != null ||
                              stateError != null ||
                              districtError != null ||
                              localBodyError != null ||
                              wardError != null ||
                              zipError != null) {
                            setState(() {
                              _hasSubmittedLocation = true;
                            });
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text(
                                  'Please fill all required location details correctly',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                backgroundColor: const Color(0xFFE05368),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                margin:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                duration: const Duration(seconds: 3),
                              ),
                            );
                            return;
                          }
                          if (vm.saveToProfile) {
                            await vm.saveCurrentAddressToProfile();
                          }
                          vm.proceedToSchedule();
                        } else {
                          if (_noPickupDatesAvailable) {
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text(
                                  'Pickup dates are not available for your local body yet. Please check again later.',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                backgroundColor: const Color(0xFFE05368),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                margin:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                duration: const Duration(seconds: 4),
                              ),
                            );
                            return;
                          }
                          // Validation: ensure pickup date is selected and not before today before confirming
                          final submitNow = DateTime.now();
                          final submitToday = DateTime(
                              submitNow.year, submitNow.month, submitNow.day);
                          if (_selectedDate == null ||
                              _selectedDate!.isBefore(submitToday)) {
                            setState(() {
                              _hasSubmittedDate = true;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text(
                                  'Please select Pickup Date before proceeding',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                backgroundColor: const Color(0xFFE05368),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                margin:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                duration: const Duration(seconds: 3),
                              ),
                            );
                            return;
                          }

                          setState(() {
                            _isConfirming = true;
                          });

                          final selectedCategories =
                              vm.categories.where((c) => c.isSelected).toList();
                          final wasteTypeText = selectedCategories.isNotEmpty
                              ? selectedCategories
                                  .map((c) => c.id == 'sanitary'
                                      ? 'Sanitary waste'
                                      : c.title.toLowerCase())
                                  .join(', ')
                              : 'Sanitary waste';

                          final scheduledDate = _selectedDate ?? DateTime.now();
                          final formattedDate =
                              '${scheduledDate.year.toString().padLeft(4, '0')}-${scheduledDate.month.toString().padLeft(2, '0')}-${scheduledDate.day.toString().padLeft(2, '0')}';
                          final displayDate =
                              '${scheduledDate.day.toString().padLeft(2, '0')}-${scheduledDate.month.toString().padLeft(2, '0')}-${scheduledDate.year.toString()}';

                          debugPrint(
                              ' Selected Date Slot: $displayDate, Time Slot: 9:00 AM – 12:00 PM');
                          debugPrint(
                              '[AddressScreen] Submitting Booking with Pickup Date: $formattedDate');

                          final email =
                              await SpHelper.getString(sp_keys.keyEmail) ??
                                  await SpHelper.getString('email') ??
                                  '';

                          const calculatedWeight = 5.0;

                          final requestData = <String, dynamic>{
                            'full_name': vm.fullNameController.text.trim(),
                            'email': email,
                            'contact_number':
                                vm.contactNumberController.text.trim(),
                            'street': vm.pickupAddressController.text.trim(),
                            'city': vm.cityController.text.trim(),
                            'zip_code': vm.zipCodeController.text.trim(),
                            'state': (vm.selectedState != null &&
                                    vm.selectedState!.isNotEmpty)
                                ? vm.selectedState!
                                : 'Kerala',
                            'district': vm.selectedDistrict ?? '',
                            'localbody': vm.selectedLocalBody ?? '',
                            'ward_name': vm.selectedWard ?? '',
                            'pickup_date': formattedDate,
                            'pickup_time_slot': (_selectedTimeSlot != null &&
                                    _selectedTimeSlot!.isNotEmpty)
                                ? _selectedTimeSlot!
                                : '9:00 AM – 12:00 PM',
                            'items_description':
                                _collectorNotesController.text.trim().isNotEmpty
                                    ? _collectorNotesController.text.trim()
                                    : 'General household waste',
                            'waste_type': wasteTypeText,
                            'weight': calculatedWeight,
                            'landmark': _landmarkController.text.trim(),
                          };

                          dynamic backendId;
                          try {
                            final response = await ApiClient().post(
                              ApiEndpoints.pickups,
                              data: requestData,
                            );
                            if (response.data is Map) {
                              backendId = response.data['id'];
                            }
                          } catch (e) {
                            debugPrint(
                                '[BookPickupScreen] Error creating pickup: $e');
                          }

                          if (!mounted || !context.mounted) return;
                          setState(() {
                            _isConfirming = false;
                          });

                          // Save order so it appears in Order History
                          final bookingId = backendId != null
                              ? 'WC-$backendId'
                              : OrderStore.instance.generateBookingId();
                          final addr = vm.pickupAddressController.text.trim();
                          final city = vm.cityController.text.trim();
                          final shortAddress = [addr, city]
                              .where((s) => s.isNotEmpty)
                              .join(', ');

                          OrderStore.instance.addOrder(
                            OrderModel(
                              bookingId: bookingId,
                              wasteType: wasteTypeText,
                              pickupDate: scheduledDate,
                              weight: calculatedWeight,
                              address: shortAddress.isNotEmpty
                                  ? shortAddress
                                  : 'Paruthippara, Thiruvananthapuram',
                              fullAddress: shortAddress.isNotEmpty
                                  ? '$shortAddress${vm.zipCodeController.text.isNotEmpty ? ' - ${vm.zipCodeController.text}' : ''}'
                                  : 'KRAA/11, Paruthippara,\nThiruvananthapuram - 695015',
                              contact: vm.fullNameController.text.isNotEmpty
                                  ? vm.fullNameController.text
                                  : 'User',
                            ),
                          );

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ReceiptTicketScreen(
                                bookingId: bookingId,
                                date: _formatLongDate(scheduledDate),
                                wasteType: wasteTypeText,
                                pickupAddress: vm
                                        .pickupAddressController.text.isNotEmpty
                                    ? '${vm.pickupAddressController.text}, ${vm.cityController.text.isNotEmpty ? vm.cityController.text : "Thiruvananthapuram"} - ${vm.zipCodeController.text.isNotEmpty ? vm.zipCodeController.text : "695015"}'
                                    : 'KRAA/11, Paruthippara,\nThiruvananthapuram - 695015',
                                contact: vm.fullNameController.text
                                            .isNotEmpty &&
                                        vm.contactNumberController.text
                                            .isNotEmpty
                                    ? '${vm.fullNameController.text} (${vm.contactNumberController.text})'
                                    : (vm.fullNameController.text.isNotEmpty
                                        ? vm.fullNameController.text
                                        : (vm.contactNumberController.text
                                                .isNotEmpty
                                            ? vm.contactNumberController.text
                                            : 'User')),
                              ),
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF131D31),
                  disabledBackgroundColor: const Color(0xFF131D31),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _isConfirming && vm.currentStep == 2
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            vm.currentStep == 2
                                ? 'Confirm Scheduling'
                                : 'Continue',
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Label with red asterisk
  Widget _buildFieldLabel(String label, {bool isRequired = true}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E242F),
          ),
        ),
        if (isRequired)
          const Text(
            ' *',
            style: TextStyle(
              color: Color(0xFFE05368),
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
            ),
          ),
      ],
    );
  }

  // Input Field Container matching design
  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    TextInputType keyboardType = TextInputType.text,
    bool hasError = false,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  hasError ? const Color(0xFFE05368) : const Color(0xFFE2E8F0),
              width: hasError ? 1.5 : 1.2,
            ),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(
              inputDecorationTheme: const InputDecorationTheme(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                fillColor: Colors.transparent,
              ),
            ),
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              onChanged: onChanged,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E242F),
              ),
              decoration: InputDecoration(
                prefixIcon: Icon(
                  prefixIcon,
                  color: const Color(0xFF94A3B8),
                  size: 20,
                ),
                hintText: hintText,
                hintStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF94A3B8),
                ),
                filled: false,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
              ),
            ),
          ),
        ),
        if (hasError && errorText != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              errorText,
              style: const TextStyle(
                color: Color(0xFFE05368),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // Multi-line Notes Field Container matching design
  Widget _buildNotesField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    int minLines = 3,
    int maxLines = 5,
  }) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 110),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              prefixIcon,
              color: const Color(0xFF94A3B8),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Theme(
              data: Theme.of(context).copyWith(
                inputDecorationTheme: const InputDecorationTheme(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  filled: false,
                  fillColor: Colors.transparent,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              child: TextField(
                controller: controller,
                minLines: minLines,
                maxLines: maxLines,
                keyboardType: TextInputType.multiline,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF1E242F),
                ),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                  ),
                  filled: false,
                  fillColor: Colors.transparent,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Dropdown selector matching Images 4 & 5
  Widget _buildDropdownSelector({
    required String? currentValue,
    required String hint,
    required VoidCallback onTap,
    bool hasError = false,
    String? errorText,
  }) {
    final bool hasValue = currentValue != null && currentValue.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: double.infinity,
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasError
                    ? const Color(0xFFE05368)
                    : const Color(0xFFF1F5F9),
                width: hasError ? 1.5 : 1.2,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    hasValue ? currentValue : hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                      color: hasValue
                          ? const Color(0xFF1E242F)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF94A3B8),
                  size: 22,
                ),
              ],
            ),
          ),
        ),
        if (hasError && errorText != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              errorText,
              style: const TextStyle(
                color: Color(0xFFE05368),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _showSelectionSheet({
    required String title,
    required List<String> items,
    required ValueChanged<String> onSelect,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      builder: (sheetContext) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E242F),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.zero,
                  children: items
                      .map(
                        (item) => ListTile(
                          title: Text(
                            item,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF1E242F),
                            ),
                          ),
                          onTap: () {
                            onSelect(item);
                            Navigator.pop(sheetContext);
                          },
                          contentPadding: EdgeInsets.zero,
                          trailing: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showWardSelectionSheet(BookingViewModel vm) {
    final localBody = vm.selectedLocalBody!;
    final future = _repo.fetchWards(localBody);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      builder: (sheetContext) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Select Ward',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E242F),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: FutureBuilder<List<String>>(
                  future: future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                        height: 180,
                        child: Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      );
                    }
                    final items = snapshot.data ?? _repo.getWards(localBody);
                    if (items.isEmpty) {
                      return const SizedBox(
                        height: 120,
                        child: Center(
                          child: Text(
                            'No wards available',
                            style: TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 14,
                            ),
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return ListTile(
                          title: Text(
                            item,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF1E242F),
                            ),
                          ),
                          onTap: () {
                            vm.setWardSelection(item);
                            if (_hasSubmittedLocation) setState(() {});
                            Navigator.pop(sheetContext);
                          },
                          contentPadding: EdgeInsets.zero,
                          trailing: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Color(0xFF94A3B8),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
