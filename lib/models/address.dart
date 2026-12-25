import 'order.dart';

/// States offered in the address form (same list as the website checkout).
const indianStates = [
  'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chhattisgarh',
  'Goa', 'Gujarat', 'Haryana', 'Himachal Pradesh', 'Jharkhand', 'Karnataka',
  'Kerala', 'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya', 'Mizoram',
  'Nagaland', 'Odisha', 'Punjab', 'Rajasthan', 'Sikkim', 'Tamil Nadu',
  'Telangana', 'Tripura', 'Uttar Pradesh', 'Uttarakhand', 'West Bengal',
  'Delhi NCR', 'Chandigarh', 'Jammu and Kashmir', 'Ladakh',
];

/// A delivery address saved on the phone.
///
/// The backend has no saved-address API, so — exactly like the website
/// (src/redux-store/address/action.js) — addresses are stored per user on the
/// device and merged with the address snapshots of the user's past orders.
class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.houseNumber,
    required this.street,
    required this.city,
    required this.state,
    required this.pincode,
    this.alternatePhoneNumber = '',
    this.landmark = '',
    this.district = '',
    this.country = 'India',
    this.addressType = 'HOME',
    this.isDefault = false,
  });

  final String id;
  final String fullName;
  final String phoneNumber;
  final String alternatePhoneNumber;
  final String houseNumber;
  final String street;
  final String landmark;
  final String city;
  final String district;
  final String state;
  final String country;
  final String pincode;

  /// HOME or WORK (backend AddressType enum).
  final String addressType;
  final bool isDefault;

  bool get isWork => addressType == 'WORK';
  String get typeLabel => isWork ? 'Work' : 'Home';

  /// "Flat 301, MG Road, New Delhi, Delhi NCR - 110001"
  String get oneLine => '$houseNumber, $street, $city, $state - $pincode';

  /// Same duplicate check as the website: phone|pincode|house|street.
  String get dedupeKey => [phoneNumber, pincode, houseNumber, street].map((v) => v.trim().toLowerCase()).join('|');

  SavedAddress copyWith({bool? isDefault}) => SavedAddress(
        id: id,
        fullName: fullName,
        phoneNumber: phoneNumber,
        alternatePhoneNumber: alternatePhoneNumber,
        houseNumber: houseNumber,
        street: street,
        landmark: landmark,
        city: city,
        district: district,
        state: state,
        country: country,
        pincode: pincode,
        addressType: addressType,
        isDefault: isDefault ?? this.isDefault,
      );

  factory SavedAddress.fromJson(Map<String, dynamic> j) {
    String s(String k) => (j[k] ?? '').toString();
    return SavedAddress(
      id: s('id'),
      fullName: s('fullName'),
      phoneNumber: s('phoneNumber'),
      alternatePhoneNumber: s('alternatePhoneNumber'),
      houseNumber: s('houseNumber'),
      street: s('street'),
      landmark: s('landmark'),
      city: s('city'),
      district: s('district'),
      state: s('state'),
      country: s('country').isEmpty ? 'India' : s('country'),
      pincode: s('pincode'),
      addressType: s('addressType').isEmpty ? 'HOME' : s('addressType'),
      isDefault: j['isDefault'] == true,
    );
  }

  /// An address taken from a past order (website: GetAddresses → fromOrders).
  factory SavedAddress.fromOrder(OrderAddress a, String id) => SavedAddress(
        id: id,
        fullName: a.fullName,
        phoneNumber: a.phoneNumber,
        alternatePhoneNumber: a.alternatePhoneNumber,
        houseNumber: a.houseNumber,
        street: a.street,
        landmark: a.landmark,
        city: a.city,
        district: a.district,
        state: a.state,
        country: a.country.isEmpty ? 'India' : a.country,
        pincode: a.pincode,
        addressType: a.addressType.isEmpty ? 'HOME' : a.addressType,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'phoneNumber': phoneNumber,
        'alternatePhoneNumber': alternatePhoneNumber,
        'houseNumber': houseNumber,
        'street': street,
        'landmark': landmark,
        'city': city,
        'district': district,
        'state': state,
        'country': country,
        'pincode': pincode,
        'addressType': addressType,
        'isDefault': isDefault,
      };

  /// Backend `OrderAddressSnapshotDTO` (website: toOrderAddressSnapshot).
  Map<String, dynamic> toOrderSnapshot() {
    String? orNull(String v) => v.trim().isEmpty ? null : v;
    return {
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'alternatePhoneNumber': orNull(alternatePhoneNumber),
      'houseNumber': houseNumber,
      'street': street,
      'landmark': orNull(landmark),
      'city': city,
      'district': orNull(district),
      'state': state,
      'country': country.isEmpty ? 'India' : country,
      'pincode': pincode,
      'addressType': addressType.isEmpty ? 'HOME' : addressType,
      'fullAddress': [houseNumber, street, landmark, city, state, pincode].where((v) => v.trim().isNotEmpty).join(', '),
    };
  }
}
