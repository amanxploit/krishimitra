import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/market_price_service.dart';

class MarketPriceCard extends StatelessWidget {
  final CropPrice price;
  final VoidCallback? onTap;

  const MarketPriceCard({
    Key? key,
    required this.price,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Determine trend color (mock trend for demo)
    final isPositive = price.modalPrice > price.minPrice;
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                children: [
                  // Crop Icon
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green[100],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _getCropIcon(price.commodity),
                      color: Colors.green[700],
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  
                  // Crop Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          price.commodity,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.green[900],
                          ),
                        ),
                        Text(
                          price.variety,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.green[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Trend Indicator
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isPositive ? Colors.green[100] : Colors.red[100],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPositive ? Icons.trending_up : Icons.trending_down,
                          size: 14,
                          color: isPositive ? Colors.green[700] : Colors.red[700],
                        ),
                        const SizedBox(width: 2),
                        Text(
                          _getMockTrend(price.commodity),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isPositive ? Colors.green[700] : Colors.red[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 16),
              
              // Price Details Row
              Row(
                children: [
                  // Modal Price (Main)
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Modal Price',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.green[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          price.formattedModalPrice,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.green[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Vertical Divider
                  Container(
                    height: 40,
                    width: 1,
                    color: Colors.green[200],
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  
                  // Price Range
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Range',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.green[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          price.formattedPriceRange,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.green[800],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Vertical Divider
                  Container(
                    height: 40,
                    width: 1,
                    color: Colors.green[200],
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  
                  // Market & Time
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Market',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.green[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          price.market,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.green[800],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatRelativeTime(price.date),
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.green[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Footer with District and Source
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 14,
                        color: Colors.green[500],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${price.district}, ${price.state}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 14,
                        color: Colors.green[400],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        price.source,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.green[500],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getMockTrend(String commodity) {
    // Mock trend based on commodity for demo
    final trends = {
      'Wheat': '+2.3%',
      'Rice': '-1.1%',
      'Cotton': '+0.8%',
      'Soybean': '0.0%',
      'Onion': '+5.2%',
      'Tomato': '-3.4%',
      'Potato': '+1.2%',
      'Turmeric': '+2.1%',
      'Gram (Chana)': '+0.5%',
      'Maize': '-0.8%',
      'Groundnut': '+1.5%',
      'Jowar (Sorghum)': '0.0%',
    };
    return trends[commodity] ?? '+0.0%';
  }

  String _formatRelativeTime(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  IconData _getCropIcon(String commodity) {
    final icons = {
      'Wheat': Icons.grain,
      'Rice': Icons.grass,
      'Cotton': Icons.nature,
      'Soybean': Icons.eco,
      'Onion': Icons.circle,
      'Tomato': Icons.local_fire_department,
      'Potato': Icons.circle_outlined,
      'Turmeric': Icons.local_fire_department,
      'Gram (Chana)': Icons.grain,
      'Maize': Icons.grass,
      'Groundnut': Icons.egg_alt,
      'Jowar (Sorghum)': Icons.grain,
    };
    return icons[commodity] ?? Icons.agriculture;
  }
}