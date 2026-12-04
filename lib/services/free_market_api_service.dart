import 'dart:convert';
import 'package:http/http.dart' as http;

/// Free Market Price Service using no-KYC APIs
/// 
/// Sources:
/// 1. Alpha Vantage (free tier, 25 req/day) - Global commodities
/// 2. TradingView public data - Delayed prices
/// 3. Enhanced mock data for Indian mandi prices (fallback)
class FreeMarketApiService {
  // Alpha Vantage - Free tier, no KYC required for basic use
  // Get free key from: https://www.alphavantage.co/support/#api-key
  static const String _alphaVantageKey = 'demo'; // Use 'demo' for testing, replace with your key
  static const String _alphaVantageBase = 'https://www.alphavantage.co/query';
  
  // TradingView - No API key needed for basic scraping
  static const String _tradingViewBase = 'https://scanner.tradingview.com/india/scan';
  
  // Commodity symbols mapping
  static const Map<String, String> _commoditySymbols = {
    'WHEAT': 'ZW=F',      // Wheat futures
    'RICE': 'ZR=F',       // Rough Rice futures  
    'COTTON': 'CT=F',     // Cotton futures
    'SOYBEAN': 'ZS=F',    // Soybean futures
    'CORN': 'ZC=F',       // Corn futures
    'SUGAR': 'SB=F',      // Sugar futures
    'COFFEE': 'KC=F',     // Coffee futures
    'COCOA': 'CC=F',      // Cocoa futures
  };

  /// Fetch global commodity prices from Alpha Vantage
  static Future<Map<String, dynamic>> fetchGlobalCommodityPrices() async {
    final prices = <String, dynamic>{};
    
    try {
      // Fetch multiple commodities (limited by free tier)
      for (final entry in _commoditySymbols.entries.take(3)) { // Limit to 3 for demo key
        final symbol = entry.value;
        final commodity = entry.key;
        
        final uri = Uri.parse(_alphaVantageBase).replace(queryParameters: {
          'function': 'GLOBAL_QUOTE',
          'symbol': symbol,
          'apikey': _alphaVantageKey,
        });
        
        final response = await http.get(uri).timeout(const Duration(seconds: 10));
        
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final quote = data['Global Quote'];
          
          if (quote != null) {
            prices[commodity] = {
              'price': double.tryParse(quote['05. price']?.toString() ?? '0') ?? 0,
              'change': double.tryParse(quote['09. change']?.toString() ?? '0') ?? 0,
              'changePercent': quote['10. change percent']?.toString() ?? '0%',
              'timestamp': quote['07. latest trading day']?.toString() ?? '',
              'source': 'Alpha Vantage (Global)',
            };
          }
        }
        
        // Rate limiting - be nice to free API
        await Future.delayed(const Duration(milliseconds: 200));
      }
    } catch (e) {
      print('Alpha Vantage Error: $e');
    }
    
    return prices;
  }

  /// Fetch from TradingView scanner (no API key)
  static Future<List<Map<String, dynamic>>> fetchTradingViewData() async {
    try {
      final payload = {
        "filter": [{"left": "name", "operation": "in_range", "right": ["MCX:COTTON", "MCX:COTTON"]}],
        "options": {"lang": "en"},
        "symbols": {},
        "columns": ["name", "close", "change", "change_abs", "volume"],
        "sort": {"sortBy": "name", "sortOrder": "asc"},
        "range": [0, 20]
      };
      
      final response = await http.post(
        Uri.parse(_tradingViewBase),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(payload),
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final items = data['data'] as List<dynamic>?;
        return items?.map((e) => e as Map<String, dynamic>).toList() ?? [];
      }
    } catch (e) {
      print('TradingView Error: $e');
    }
    return [];
  }

  /// Get enhanced Indian mandi prices (mock but realistic)
  /// This is the primary data source for Indian context
  static List<Map<String, dynamic>> getIndianMandiPrices({
    String? stateFilter,
    String? searchQuery,
  }) {
    // Realistic Indian mandi prices for Maharashtra (Mumbai region)
    final mandiPrices = [
      {
        'commodity': 'Wheat',
        'variety': 'Lokwan',
        'market': 'Mumbai APMC',
        'district': 'Mumbai',
        'state': 'Maharashtra',
        'minPrice': 2150,
        'maxPrice': 2250,
        'modalPrice': 2200,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '+2.3%',
        'trendDirection': 'up',
      },
      {
        'commodity': 'Rice',
        'variety': 'Basmati',
        'market': 'Vashi Market',
        'district': 'Thane',
        'state': 'Maharashtra',
        'minPrice': 3200,
        'maxPrice': 3400,
        'modalPrice': 3300,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 3)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '-1.1%',
        'trendDirection': 'down',
      },
      {
        'commodity': 'Cotton',
        'variety': 'Shankar-6',
        'market': 'Nagpur Market',
        'district': 'Nagpur',
        'state': 'Maharashtra',
        'minPrice': 6800,
        'maxPrice': 7200,
        'modalPrice': 7000,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 1)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '+0.8%',
        'trendDirection': 'up',
      },
      {
        'commodity': 'Soybean',
        'variety': 'JS-9560',
        'market': 'Akola Market',
        'district': 'Akola',
        'state': 'Maharashtra',
        'minPrice': 4500,
        'maxPrice': 4700,
        'modalPrice': 4600,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 4)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '0.0%',
        'trendDirection': 'stable',
      },
      {
        'commodity': 'Onion',
        'variety': 'Red',
        'market': 'Lasalgaon Market',
        'district': 'Nashik',
        'state': 'Maharashtra',
        'minPrice': 1800,
        'maxPrice': 2200,
        'modalPrice': 2000,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '+5.2%',
        'trendDirection': 'up',
      },
      {
        'commodity': 'Tomato',
        'variety': 'Hybrid',
        'market': 'Pune Market',
        'district': 'Pune',
        'state': 'Maharashtra',
        'minPrice': 1200,
        'maxPrice': 1800,
        'modalPrice': 1500,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 1)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '-3.4%',
        'trendDirection': 'down',
      },
      {
        'commodity': 'Potato',
        'variety': 'Kufri Jyoti',
        'market': 'Ahmednagar Market',
        'district': 'Ahmednagar',
        'state': 'Maharashtra',
        'minPrice': 1400,
        'maxPrice': 1600,
        'modalPrice': 1500,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 3)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '+1.2%',
        'trendDirection': 'up',
      },
      {
        'commodity': 'Turmeric',
        'variety': 'Salem',
        'market': 'Sangli Market',
        'district': 'Sangli',
        'state': 'Maharashtra',
        'minPrice': 8500,
        'maxPrice': 9200,
        'modalPrice': 8800,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 5)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '+2.1%',
        'trendDirection': 'up',
      },
      {
        'commodity': 'Gram (Chana)',
        'variety': 'Desi',
        'market': 'Latur Market',
        'district': 'Latur',
        'state': 'Maharashtra',
        'minPrice': 5200,
        'maxPrice': 5500,
        'modalPrice': 5350,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '+0.5%',
        'trendDirection': 'up',
      },
      {
        'commodity': 'Maize',
        'variety': 'Hybrid',
        'market': 'Jalgaon Market',
        'district': 'Jalgaon',
        'state': 'Maharashtra',
        'minPrice': 1900,
        'maxPrice': 2100,
        'modalPrice': 2000,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 1)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '-0.8%',
        'trendDirection': 'down',
      },
      {
        'commodity': 'Groundnut',
        'variety': 'Bold',
        'market': 'Dhule Market',
        'district': 'Dhule',
        'state': 'Maharashtra',
        'minPrice': 5500,
        'maxPrice': 5800,
        'modalPrice': 5650,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 3)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '+1.5%',
        'trendDirection': 'up',
      },
      {
        'commodity': 'Jowar (Sorghum)',
        'variety': 'Maldandi',
        'market': 'Solapur Market',
        'district': 'Solapur',
        'state': 'Maharashtra',
        'minPrice': 2800,
        'maxPrice': 3000,
        'modalPrice': 2900,
        'unit': 'Quintal',
        'arrivalDate': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
        'source': 'Agmarknet (Demo)',
        'trend': '0.0%',
        'trendDirection': 'stable',
      },
    ];

    // Apply filters
    var filtered = mandiPrices;
    
    if (stateFilter != null && stateFilter.isNotEmpty) {
      filtered = filtered.where((item) => 
        item['state'].toString().toLowerCase().contains(stateFilter.toLowerCase())
      ).toList();
    }
    
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((item) => 
        item['commodity'].toString().toLowerCase().contains(query) ||
        item['variety'].toString().toLowerCase().contains(query) ||
        item['market'].toString().toLowerCase().contains(query) ||
        item['district'].toString().toLowerCase().contains(query)
      ).toList();
    }
    
    // Sort by date (newest first)
    filtered.sort((a, b) => DateTime.parse(b['arrivalDate'] as String).compareTo(DateTime.parse(a['arrivalDate'] as String)));
    
    return filtered;
  }

  /// Main method - combines free APIs with Indian mandi data
  static Future<List<Map<String, dynamic>>> getMarketPrices({
    String? state,
    String? searchQuery,
  }) async {
    final results = <Map<String, dynamic>>[];
    
    // 1. Get Indian mandi prices (primary source for Indian context)
    final mandiPrices = getIndianMandiPrices(
      stateFilter: state,
      searchQuery: searchQuery,
    );
    results.addAll(mandiPrices);
    
    // 2. Try to enhance with global commodity prices (optional)
    try {
      final globalPrices = await fetchGlobalCommodityPrices();
      // Could merge global trends here for reference
      print('Global prices fetched: ${globalPrices.keys.join(", ")}');
    } catch (e) {
      print('Global price fetch skipped: $e');
    }
    
    return results;
  }

  /// Get unique values for filters
  static Future<Map<String, List<String>>> getFilterOptions() async {
    final prices = await getMarketPrices();
    
    final commodities = prices.map((p) => p['commodity'] as String).toSet().toList()..sort();
    final markets = prices.map((p) => p['market'] as String).toSet().toList()..sort();
    final states = prices.map((p) => p['state'] as String).toSet().toList()..sort();
    final districts = prices.map((p) => p['district'] as String).toSet().toList()..sort();
    
    return {
      'commodities': ['All', ...commodities],
      'markets': ['All', ...markets],
      'states': ['All', ...states],
      'districts': ['All', ...districts],
    };
  }

  /// Simulate daily price variation for demo realism
  static Map<String, dynamic> simulateDailyVariation(Map<String, dynamic> price) {
    final modalPrice = price['modalPrice'] as num;
    final variation = (modalPrice * 0.02 * (DateTime.now().millisecond % 100 - 50) / 50).round();
    final newModal = (modalPrice + variation).clamp(price['minPrice'] as num, price['maxPrice'] as num);
    
    return {
      ...price,
      'modalPrice': newModal,
      'trend': variation > 0 ? '+${(variation/modalPrice*100).toStringAsFixed(1)}%' : 
               variation < 0 ? '${(variation/modalPrice*100).toStringAsFixed(1)}%' : '0.0%',
      'trendDirection': variation > 0 ? 'up' : variation < 0 ? 'down' : 'stable',
      'arrivalDate': DateTime.now().toIso8601String(),
    };
  }
}