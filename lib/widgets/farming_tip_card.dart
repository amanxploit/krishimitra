import 'package:flutter/material.dart';
import '../services/farming_tips_service.dart';

class FarmingTipCard extends StatelessWidget {
  final FarmingTip tip;
  final VoidCallback? onTap;

  const FarmingTipCard({
    Key? key,
    required this.tip,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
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
                  // Category Icon
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tip.color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      tip.icon,
                      color: tip.color,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  
                  // Category & Subcategory
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tip.category,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: tip.color,
                          ),
                        ),
                        Text(
                          tip.title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.green[900],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Difficulty Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getDifficultyColor(tip.difficulty).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      tip.difficulty,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _getDifficultyColor(tip.difficulty),
                      ),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Description
              Text(
                tip.description,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.green[700],
                  height: 1.4,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              
              const SizedBox(height: 12),
              
              // Meta Info Row
              Row(
                children: [
                  // Season
                  _buildMetaItem(
                    icon: Icons.calendar_today,
                    label: tip.season,
                    color: Colors.blue[700]!,
                  ),
                  const SizedBox(width: 16),
                  
                  // Cost
                  _buildMetaItem(
                    icon: Icons.attach_money,
                    label: tip.cost,
                    color: Colors.green[700]!,
                  ),
                  const SizedBox(width: 16),
                  
                  // Difficulty
                  _buildMetaItem(
                    icon: Icons.star,
                    label: tip.difficulty,
                    color: _getDifficultyColor(tip.difficulty),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Tags
              if (tip.tags.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: tip.tags.take(4).map((tag) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green[200]!),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.green[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              
              // If more tags
              if (tip.tags.length > 4)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '+${tip.tags.length - 4} more topics',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.green[500],
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaItem({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Expanded(
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Color _getDifficultyColor(String difficulty) {
    switch (difficulty) {
      case 'Very Easy':
        return Colors.green[700]!;
      case 'Easy':
        return Colors.blue[700]!;
      case 'Medium':
        return Colors.amber[700]!;
      case 'Hard':
        return Colors.red[700]!;
      default:
        return Colors.grey[700]!;
    }
  }
}