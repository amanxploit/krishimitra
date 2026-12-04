import 'dart:convert';
import 'package:http/http.dart' as http;
import 'real_market_data_service.dart';

class CropPrice {
  final String commodity;
  final String variety;
  final String market;
  final String district;
  final String state;
  final double minPrice;
  final double maxPrice;
  final double modalPrice;
  final String unit;
  final DateTime date;
  final String source;
  final String trend;
  final String trendDirection;
  final bool isRealData;

  CropPrice({
    required this.commodity,
    required this.variety,
    required this.market,
    required this.district,
    required this.state,
    required this.minPrice,
    required this.maxPrice,
    required this.modalPrice,
    required this.unit,
    required this.date,
    required this.source,
    required this.trend,
    required this.trendDirection,
    this.isRealData = false,
  });

  factory CropPrice.fromJson(Map<String, dynamic> json) {
    return CropPrice(
      commodity: json['commodity']?.toString() ?? '',
      variety: json['variety']?.toString() ?? '',
      market: json['market']?.toString() ?? '',
      district: json['district']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      minPrice: (json['minPrice'] ?? json['min_price'] ?? 0).toDouble(),
      maxPrice: (json['maxPrice'] ?? json['max_price'] ?? 0).toDouble(),
      modalPrice: (json['modalPrice'] ?? json['modal_price'] ?? 0).toDouble(),
      unit: json['unit']?.toString() ?? 'Quintal',
      date: DateTime.tryParse(json['arrivalDate']?.toString() ?? json['date']?.toString() ?? '') ?? DateTime.now(),
      source: json['source']?.toString() ?? 'Agmarknet',
      trend: json['trend']?.toString() ?? '0.0%',
      trendDirection: json['trendDirection']?.toString() ?? 'stable',
      isRealData: json['isRealData'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'commodity': commodity,
      'variety': variety,
      'market': market,
      'district': district,
      'state': state,
      'minPrice': minPrice,
      'maxPrice': maxPrice,
      'modalPrice': modalPrice,
      'unit': unit,
      'date': date.toIso8601String(),
      'source': source,
      'trend': trend,
      'trendDirection': trendDirection,
      'isRealData': isRealData,
    };
  }

  // Formatted price for display
  String get formattedModalPrice => '₹${modalPrice.toStringAsFixed(0)}/$unit';
  String get formattedPriceRange => '₹${minPrice.toStringAsFixed(0)} - ${maxPrice.toStringAsFixed(0)}/$unit';
  bool get isPositiveTrend => trendDirection == 'up';
  String get dataSourceLabel => isRealData ? '🔴 Live' : '🟡 Reference';
}

class MarketPriceService {
  /// Main method - uses real data service (tries multiple free sources)
  static Future<List<CropPrice>> getMarketPrices({
    String? state,
    String? searchQuery,
    bool forceRefresh = false,
  }) async {
    try {
      final rawPrices = await RealMarketDataService.fetchRealMarketPrices(
        state: state,
        commodity: searchQuery,
      );
      
      return rawPrices
          .map((json) => CropPrice.fromJson(json))
          .toList();
    } catch (e) {
      print('Market Price Service Error: $e');
      return [];
    }
  }

  /// Get unique commodities for filter dropdown
  static Future<List<String>> getCommodities() async {
    final prices = await getMarketPrices();
    final commodities = prices.map((p) => p.commodity).toSet().toList();
    commodities.sort();
    return commodities;
  }

  /// Get unique markets for filter dropdown
  static Future<List<String>> getMarkets() async {
    final prices = await getMarketPrices();
    final markets = prices.map((p) => p.market).toSet().toList();
    markets.sort();
    return markets;
  }

  /// Get unique states
  static Future<List<String>> getStates() async {
    final prices = await getMarketPrices();
    final states = prices.map((p) => p.state).toSet().toList();
    states.sort();
    return states;
  }

  /// Get unique districts
  static Future<List<String>> getDistricts() async {
    final prices = await getMarketPrices();
    final districts = prices.map((p) => p.district).toSet().toList();
    districts.sort();
    return districts;
  }

  /// Refresh prices
  static Future<List<CropPrice>> refreshPrices() async {
    return getMarketPrices(forceRefresh: true);
  }
}