import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/ip_location_service.dart';

final userCountryProvider = FutureProvider<String?>((ref) async {
  final locationService = ref.watch(ipLocationServiceProvider);
  return await locationService.getUserCountry();
});
