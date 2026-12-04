import 'package:flutter/material.dart';

/// Farming Tips Service - Comprehensive agricultural knowledge base
/// All content is free, offline-capable, and tailored for Indian farmers
class FarmingTipsService {
  /// Get all farming tips organized by category
  static List<FarmingTip> getAllTips() {
    return [
      // SOIL HEALTH & FERTILITY
      FarmingTip(
        id: 'soil_01',
        title: 'Organic Compost Making',
        category: 'Soil Health',
        subcategory: 'Composting',
        description: 'Learn to make nutrient-rich compost from farm waste, kitchen scraps, and cattle dung. Reduces fertilizer costs by 40-60%.',
        detailedContent: _compostMakingContent(),
        icon: Icons.eco,
        color: Colors.brown,
        difficulty: 'Easy',
        season: 'All Seasons',
        cost: 'Very Low',
        tags: ['organic', 'compost', 'fertilizer', 'cost-saving'],
        imageUrl: 'assets/images/compost.jpg',
        videoUrl: 'https://youtube.com/watch?v=compost-making',
      ),
      FarmingTip(
        id: 'soil_02',
        title: 'Vermicomposting with Earthworms',
        category: 'Soil Health',
        subcategory: 'Vermicompost',
        description: 'Produce premium organic fertilizer using earthworms. Higher nutrient content than regular compost. Ready in 45-60 days.',
        detailedContent: _vermicompostContent(),
        icon: Icons.bug_report,
        color: Colors.green[800]!,
        difficulty: 'Medium',
        season: 'All Seasons',
        cost: 'Low',
        tags: ['vermicompost', 'earthworms', 'organic', 'premium-fertilizer'],
      ),
      FarmingTip(
        id: 'soil_03',
        title: 'Green Manuring (Dhaincha/Sunnhemp)',
        category: 'Soil Health',
        subcategory: 'Green Manure',
        description: 'Grow dhaincha or sunnhemp for 45 days, then incorporate into soil. Adds 60-80 kg nitrogen/hectare naturally.',
        detailedContent: _greenManureContent(),
        icon: Icons.grass,
        color: Colors.green[600]!,
        difficulty: 'Easy',
        season: 'Pre-monsoon (May-June)',
        cost: 'Low (seed cost only)',
        tags: ['green-manure', 'nitrogen', 'dhaincha', 'sunnhemp'],
      ),
      FarmingTip(
        id: 'soil_04',
        title: 'Soil Testing & pH Management',
        category: 'Soil Health',
        subcategory: 'Testing',
        description: 'Test soil every 2-3 years. Maintain pH 6.0-7.5 for most crops. Use lime for acidic, gypsum for alkaline soils.',
        detailedContent: _soilTestingContent(),
        icon: Icons.science,
        color: Colors.blue[700]!,
        difficulty: 'Easy',
        season: 'Post-harvest (Oct-Nov)',
        cost: '₹500-1000 per sample',
        tags: ['soil-test', 'ph', 'lime', 'gypsum'],
      ),

      // WATER MANAGEMENT & IRRIGATION
      FarmingTip(
        id: 'water_01',
        title: 'Drip Irrigation Setup & Maintenance',
        category: 'Water Management',
        subcategory: 'Drip Irrigation',
        description: 'Save 40-60% water vs flood irrigation. Increases yield 20-30%. Government subsidy up to 55% available.',
        detailedContent: _dripIrrigationContent(),
        icon: Icons.water_drop,
        color: Colors.blue[600]!,
        difficulty: 'Medium',
        season: 'Pre-season (Before sowing)',
        cost: '₹40,000-60,000/acre (after subsidy)',
        tags: ['drip-irrigation', 'water-saving', 'subsidy', 'yield-increase'],
      ),
      FarmingTip(
        id: 'water_02',
        title: 'Rainwater Harvesting for Farm Ponds',
        category: 'Water Management',
        subcategory: 'Rainwater Harvesting',
        description: 'Build farm ponds to capture monsoon runoff. 1 hectare pond stores 5000-10000 cubic meters for dry season.',
        detailedContent: _rainwaterHarvestingContent(),
        icon: Icons.cloud_queue,
        color: Colors.blue[700]!,
        difficulty: 'Hard',
        season: 'Pre-monsoon (April-May)',
        cost: '₹2-5 lakhs (MGNREGA support available)',
        tags: ['farm-pond', 'rainwater', 'monsoon', 'water-security'],
      ),
      FarmingTip(
        id: 'water_03',
        title: 'Mulching for Moisture Conservation',
        category: 'Water Management',
        subcategory: 'Mulching',
        description: 'Cover soil with straw, plastic, or crop residue. Reduces evaporation 50-70%, suppresses weeds, moderates soil temperature.',
        detailedContent: _mulchingContent(),
        icon: Icons.agriculture,
        color: Colors.amber[700]!,
        difficulty: 'Easy',
        season: 'After sowing/transplanting',
        cost: '₹2,000-5,000/acre',
        tags: ['mulching', 'moisture', 'weed-control', 'temperature'],
      ),
      FarmingTip(
        id: 'water_04',
        title: 'Deficit Irrigation for Cotton',
        category: 'Water Management',
        subcategory: 'Deficit Irrigation',
        description: 'Apply 60-70% of full irrigation during non-critical stages. Saves 30% water with minimal yield loss in cotton.',
        detailedContent: _deficitIrrigationContent(),
        icon: Icons.water,
        color: Colors.teal[600]!,
        difficulty: 'Medium',
        season: 'Cotton growing season',
        cost: 'Saves irrigation cost',
        tags: ['cotton', 'deficit-irrigation', 'water-efficiency'],
      ),

      // CROP PROTECTION & PEST MANAGEMENT
      FarmingTip(
        id: 'pest_01',
        title: 'Integrated Pest Management (IPM) for Cotton',
        category: 'Crop Protection',
        subcategory: 'IPM',
        description: 'Combine biological, cultural, and chemical methods. Use pheromone traps, neem oil, and targeted spraying only when ETL reached.',
        detailedContent: _ipmCottonContent(),
        icon: Icons.bug_report,
        color: Colors.red[600]!,
        difficulty: 'Medium',
        season: 'Cotton season',
        cost: '₹3,000-5,000/acre',
        tags: ['cotton', 'ipm', 'pheromone-traps', 'neem-oil', 'etl'],
      ),
      FarmingTip(
        id: 'pest_02',
        title: 'Bio-pesticides: Neem, BT, NPV',
        category: 'Crop Protection',
        subcategory: 'Bio-pesticides',
        description: 'Use neem oil (3%), BT (1kg/ha), NPV (250 LE/ha) for bollworm, spodoptera. Safe for beneficial insects, no residue.',
        detailedContent: _biopesticidesContent(),
        icon: Icons.science,
        color: Colors.green[700]!,
        difficulty: 'Easy',
        season: 'As per pest incidence',
        cost: '₹500-1500/acre',
        tags: ['neem', 'bt', 'npv', 'bio-pesticide', 'organic'],
      ),
      FarmingTip(
        id: 'pest_03',
        title: 'Disease Management: Blast in Rice',
        category: 'Crop Protection',
        subcategory: 'Disease Control',
        description: 'Treat seeds with carbendazim (2g/kg). Spray tricyclazole (0.06%) at tillering and panicle initiation. Use resistant varieties.',
        detailedContent: _blastRiceContent(),
        icon: Icons.healing,
        color: Colors.orange[700]!,
        difficulty: 'Medium',
        season: 'Rice season (July-Oct)',
        cost: '₹1,500-2,500/acre',
        tags: ['rice', 'blast', 'fungicide', 'resistant-varieties'],
      ),
      FarmingTip(
        id: 'pest_04',
        title: 'Fall Armyworm Management in Maize',
        category: 'Crop Protection',
        subcategory: 'Invasive Pest',
        description: 'Monitor with pheromone traps. Apply emamectin benzoate (5% SG) @ 200g/ha or spinetoram (11.7% SC) @ 170ml/ha at early instar.',
        detailedContent: _fallArmywormContent(),
        icon: Icons.warning,
        color: Colors.red[700]!,
        difficulty: 'Medium',
        season: 'Maize season (June-Sept)',
        cost: '₹800-1200/acre',
        tags: ['maize', 'fall-armyworm', 'invasive', 'pheromone-trap'],
      ),

      // CROP-SPECIFIC PRACTICES
      FarmingTip(
        id: 'crop_01',
        title: 'SRI Method for Rice (System of Rice Intensification)',
        category: 'Crop Practices',
        subcategory: 'Rice - SRI',
        description: 'Transplant 12-day seedlings singly at 25x25cm. Alternate wetting-drying. Use cono-weeder. Yields 6-8 tons/ha vs 4-5 tons conventional.',
        detailedContent: _sriRiceContent(),
        icon: Icons.grass,
        color: Colors.green[600]!,
        difficulty: 'Medium',
        season: 'Kharif (June-July transplanting)',
        cost: 'Similar to conventional',
        tags: ['rice', 'sri', 'yield-increase', 'water-saving', 'transplanting'],
      ),
      FarmingTip(
        id: 'crop_02',
        title: 'High Density Planting in Cotton',
        category: 'Crop Practices',
        subcategory: 'Cotton - HDP',
        description: 'Plant at 60x10cm or 45x15cm spacing (1.1-1.5 lakh plants/ha). Early maturity, suitable for mechanical harvesting. 20-25% higher yield.',
        detailedContent: _hdpCottonContent(),
        icon: Icons.nature,
        color: Colors.brown[600]!,
        difficulty: 'Medium',
        season: 'Kharif (May-June sowing)',
        cost: 'Higher seed cost, lower labor',
        tags: ['cotton', 'high-density', 'mechanical-harvest', 'yield'],
      ),
      FarmingTip(
        id: 'crop_03',
        title: 'Intercropping: Cotton + Pigeonpea (6:2)',
        category: 'Crop Practices',
        subcategory: 'Intercropping',
        description: '6 rows cotton : 2 rows pigeonpea. Pigeonpea fixes nitrogen, reduces pest pressure. Additional income from pigeonpea.',
        detailedContent: _intercropCottonPigeonpeaContent(),
        icon: Icons.agriculture,
        color: Colors.amber[600]!,
        difficulty: 'Easy',
        season: 'Kharif (June sowing)',
        cost: 'Minimal additional cost',
        tags: ['intercropping', 'cotton', 'pigeonpea', 'nitrogen-fixation'],
      ),
      FarmingTip(
        id: 'crop_04',
        title: 'Soybean - Broad Bed Furrow (BBF) System',
        category: 'Crop Practices',
        subcategory: 'Soybean - BBF',
        description: 'Make 1.2m wide beds with 30cm furrows. Sow 2 rows on bed. Improves drainage, aeration. 15-20% yield increase in heavy soils.',
        detailedContent: _bbfSoybeanContent(),
        icon: Icons.landscape,
        color: Colors.green[700]!,
        difficulty: 'Medium',
        season: 'Kharif (June-July sowing)',
        cost: 'BBF implement rental ₹500/hr',
        tags: ['soybean', 'bbf', 'drainage', 'heavy-soil'],
      ),

      // POST-HARVEST & VALUE ADDITION
      FarmingTip(
        id: 'post_01',
        title: 'Scientific Storage of Food Grains',
        category: 'Post-Harvest',
        subcategory: 'Storage',
        description: 'Dry grains to 12-14% moisture. Use hermetic bags (PICS) or metal bins with phosphine fumigation. Prevents 10-15% storage losses.',
        detailedContent: _grainStorageContent(),
        icon: Icons.inventory,
        color: Colors.brown[700]!,
        difficulty: 'Easy',
        season: 'Post-harvest',
        cost: '₹100-200/bag (PICS bags)',
        tags: ['storage', 'grains', 'hermetic', 'phosphine', 'loss-prevention'],
      ),
      FarmingTip(
        id: 'post_02',
        title: 'Onion Storage Structures (Ventilated)',
        category: 'Post-Harvest',
        subcategory: 'Onion Storage',
        description: 'Build low-cost ventilated storage (bamboo/wood frame, mesh sides). Cure onions 7-10 days before storage. Reduces losses from 30% to <5%.',
        detailedContent: _onionStorageContent(),
        icon: Icons.home,
        color: Colors.orange[600]!,
        difficulty: 'Medium',
        season: 'Post-harvest (April-May)',
        cost: '₹50,000-1 lakh for 50-ton structure',
        tags: ['onion', 'storage', 'ventilation', 'curing'],
      ),
      FarmingTip(
        id: 'post_03',
        title: 'Tomato Processing: Puree & Powder',
        category: 'Post-Harvest',
        subcategory: 'Value Addition',
        description: 'Make tomato puree (concentrate 6x) or spray-dried powder. Reduces transport cost 80%. Shelf life 12-18 months. Higher farm-gate price.',
        detailedContent: _tomatoProcessingContent(),
        icon: Icons.local_dining,
        color: Colors.red[600]!,
        difficulty: 'Hard',
        season: 'Glut season (Dec-Feb)',
        cost: '₹5-10 lakhs for small unit',
        tags: ['tomato', 'processing', 'puree', 'powder', 'value-addition'],
      ),

      // FARM MECHANIZATION
      FarmingTip(
        id: 'mech_01',
        title: 'Custom Hiring Centers (CHC) for Machinery',
        category: 'Mechanization',
        subcategory: 'Custom Hiring',
        description: 'Form FPO/Group to buy tractor, rotavator, harvester. Rent to members at 30-50% lower than market. Govt subsidy 40-50% (SMAM scheme).',
        detailedContent: _chcContent(),
        icon: Icons.local_shipping,
        color: Colors.blue[700]!,
        difficulty: 'Medium',
        season: 'Year-round',
        cost: '₹20-50 lakhs (group investment)',
        tags: ['chc', 'custom-hiring', 'tractor', 'subsidy', 'fpo'],
      ),
      FarmingTip(
        id: 'mech_02',
        title: 'Drone Spraying for Pesticides/Fertilizers',
        category: 'Mechanization',
        subcategory: 'Drone Technology',
        description: 'Spray 1 acre in 5-7 minutes. Uses 90% less water. Uniform coverage. Reduces operator exposure. DGCA certification required.',
        detailedContent: _droneSprayingContent(),
        icon: Icons.flight,
        color: Colors.purple[600]!,
        difficulty: 'Hard',
        season: 'As needed',
        cost: '₹300-500/acre (service) or ₹5-8 lakhs (own drone)',
        tags: ['drone', 'spraying', 'precision-ag', 'water-saving'],
      ),

      // CLIMATE RESILIENCE & WEATHER
      FarmingTip(
        id: 'climate_01',
        title: 'Contingency Crop Planning for Delayed Monsoon',
        category: 'Climate Resilience',
        subcategory: 'Contingency Planning',
        description: 'If monsoon delayed >2 weeks: Switch to short-duration varieties (90-100 days), drought-tolerant crops (millets, pulses), or fodder crops.',
        detailedContent: _contingencyPlanningContent(),
        icon: Icons.cloud_off,
        color: Colors.grey[700]!,
        difficulty: 'Medium',
        season: 'Pre-monsoon (May-June)',
        cost: 'Planning only',
        tags: ['contingency', 'delayed-monsoon', 'short-duration', 'drought-tolerant'],
      ),
      FarmingTip(
        id: 'climate_02',
        title: 'Heat Stress Management in Wheat',
        category: 'Climate Resilience',
        subcategory: 'Heat Stress',
        description: 'Terminal heat stress (>35°C during grain fill) reduces yield. Sow by Nov 15. Use heat-tolerant varieties (HD 3086, DBW 187). Light irrigation at grain fill.',
        detailedContent: _heatStressWheatContent(),
        icon: Icons.wb_sunny,
        color: Colors.orange[700]!,
        difficulty: 'Easy',
        season: 'Rabi (Nov-Mar)',
        cost: 'Variety seed cost only',
        tags: ['wheat', 'heat-stress', 'terminal-heat', 'tolerant-varieties'],
      ),

      // MARKETING & INCOME ENHANCEMENT
      FarmingTip(
        id: 'market_01',
        title: 'e-NAM Registration & Online Selling',
        category: 'Marketing',
        subcategory: 'e-NAM',
        description: 'Register on e-NAM portal. Sell to buyers across India. Transparent pricing, online payment. 1000+ mandis connected. No middleman commission.',
        detailedContent: _enamContent(),
        icon: Icons.shopping_cart,
        color: Colors.blue[600]!,
        difficulty: 'Easy',
        season: 'Year-round',
        cost: 'Free registration',
        tags: ['e-nam', 'online-selling', 'transparent', 'mandi'],
      ),
      FarmingTip(
        id: 'market_02',
        title: 'FPO Formation & Collective Marketing',
        category: 'Marketing',
        subcategory: 'FPO',
        description: 'Form Farmer Producer Organization (100+ members). Collective input purchase (15-20% cheaper), collective selling (10-15% better price). Govt grant up to ₹18 lakhs.',
        detailedContent: _fpoContent(),
        icon: Icons.groups,
        color: Colors.green[700]!,
        difficulty: 'Hard',
        season: 'Year-round',
        cost: '₹50,000-1 lakh initial',
        tags: ['fpo', 'collective', 'marketing', 'input-purchase', 'grant'],
      ),

      // GOVERNMENT SCHEMES
      FarmingTip(
        id: 'scheme_01',
        title: 'PM-KISAN: ₹6000/year Direct Benefit',
        category: 'Govt Schemes',
        subcategory: 'Income Support',
        description: 'All landholding farmers eligible. ₹2000 x 3 installments. Register at pmkisan.gov.in or CSC. Aadhaar & bank account mandatory.',
        detailedContent: _pmkisanContent(),
        icon: Icons.account_balance_wallet,
        color: Colors.green[800]!,
        difficulty: 'Very Easy',
        season: 'Year-round',
        cost: 'Free',
        tags: ['pm-kisan', 'income-support', 'direct-benefit', 'registration'],
      ),
      FarmingTip(
        id: 'scheme_02',
        title: 'PMFBY: Crop Insurance at 2% Premium',
        category: 'Govt Schemes',
        subcategory: 'Crop Insurance',
        description: 'Kharif: 2% premium, Rabi: 1.5%, Commercial: 5%. Covers yield loss, prevented sowing, post-harvest loss. Enroll through bank/CSC before cutoff date.',
        detailedContent: _pmfbyContent(),
        icon: Icons.security,
        color: Colors.blue[800]!,
        difficulty: 'Easy',
        season: 'Before season (June for Kharif, Nov for Rabi)',
        cost: '2% of sum insured',
        tags: ['pmfby', 'crop-insurance', 'premium', 'yield-loss'],
      ),
      FarmingTip(
        id: 'scheme_03',
        title: 'Soil Health Card: Free Soil Testing',
        category: 'Govt Schemes',
        subcategory: 'Soil Health Card',
        description: 'Free soil testing every 2 years. Get nutrient status & fertilizer recommendations. Collect sample, submit at agriculture office. Results in 15-30 days.',
        detailedContent: _soilHealthCardContent(),
        icon: Icons.assignment,
        color: Colors.brown[600]!,
        difficulty: 'Very Easy',
        season: 'Post-harvest (Oct-Dec)',
        cost: 'Free',
        tags: ['soil-health-card', 'free-testing', 'fertilizer-recommendation'],
      ),
    ];
  }

  /// Get tips by category
  static List<FarmingTip> getTipsByCategory(String category) {
    return getAllTips().where((tip) => tip.category == category).toList();
  }

  /// Get all categories
  static List<String> getCategories() {
    final tips = getAllTips();
    final categories = tips.map((t) => t.category).toSet().toList();
    categories.sort();
    return categories;
  }

  /// Search tips
  static List<FarmingTip> searchTips(String query) {
    final lowerQuery = query.toLowerCase();
    return getAllTips().where((tip) =>
      tip.title.toLowerCase().contains(lowerQuery) ||
      tip.description.toLowerCase().contains(lowerQuery) ||
      tip.category.toLowerCase().contains(lowerQuery) ||
      tip.tags.any((tag) => tag.toLowerCase().contains(lowerQuery))
    ).toList();
  }

  // ============ DETAILED CONTENT METHODS ============
  // These would be loaded from JSON/assets in production

  static String _compostMakingContent() => '''
**Step-by-Step Compost Making:**

**Materials Needed:**
- Farm waste: crop residue, straw, leaves (carbon-rich "browns")
- Kitchen waste: vegetable peels, fruit skins (nitrogen-rich "greens")
- Cattle dung/urine (activator)
- Water

**Process:**
1. **Select Site**: Shaded, well-drained area near water source
2. **Build Pile**: Layer 15cm browns → 10cm greens → 2cm dung slurry → repeat
3. **Size**: Minimum 1m x 1m x 1m for proper heating
4. **Moisture**: Keep damp like wrung sponge (50-60%)
5. **Turn**: Every 7-10 days for aeration
6. **Maturity**: 60-90 days - dark, crumbly, earthy smell

**Tips:**
- Add rock phosphate (2%) for phosphorus
- Use compost starter culture for faster decomposition
- Apply 5-10 tons/acre before sowing
''';

  static String _vermicompostContent() => '''
**Vermicomposting Process:**

**Setup:**
- Bed size: 3m x 1m x 0.5m (brick/concrete/HDPE)
- Bedding: coconut coir, shredded paper, aged manure
- Worms: Eisenia fetida (red wigglers) - 1kg per sq meter

**Feeding:**
- Add 2-3cm organic waste every 3-4 days
- Avoid: citrus, onion, garlic, meat, dairy, oily food
- Maintain 60-70% moisture, 20-30°C temperature

**Harvesting:**
- Stop feeding 1 week before harvest
- Move compost to one side, add fresh bedding/food other side
- Worms migrate - collect vermicompost after 2-3 days
- Sieve (4mm) for fine product

**Economics:**
- 1 bed produces 1-1.5 tons/year
- Sell at ₹10-15/kg
- ROI: 200-300% in first year
''';

  static String _greenManureContent() => '''
**Green Manuring with Dhaincha/Sunnhemp:**

**Crops:**
- **Dhaincha (Sesbania aculeata)**: Fast growth, 60-80 kg N/ha, tolerates waterlogging
- **Sunnhemp (Crotalaria juncea)**: 70-90 kg N/ha, good for nematode suppression

**Practice:**
1. Sow 20-25 kg/ha seed (broadcast or line sowing 30cm)
2. Grow 45-60 days (until flowering)
3. Incorporate with rotavator/plough
4. Wait 10-15 days before next crop

**Benefits:**
- Adds 60-90 kg nitrogen/ha (saves 1.5-2 bags urea)
- Improves soil structure, water holding capacity
- Suppresses weeds, nematodes
- Adds organic matter (5-8 tons/ha biomass)

**Best for:** Rice-wheat, cotton, sugarcane systems
''';

  static String _soilTestingContent() => '''
**Soil Testing Guide:**

**When to Test:**
- Every 2-3 years
- Post-harvest (Oct-Nov) before rabi
- After 3-4 years of continuous cropping

**How to Sample:**
1. Divide field into 1-2 ha units
2. Collect 15-20 sub-samples (0-15cm depth) in zigzag
3. Mix thoroughly, take 500g composite sample
4. Label with farmer name, field, crop history

**Key Parameters:**
- **pH**: 6.0-7.5 ideal (lime if <5.5, gypsum if >8.5)
- **EC**: <1 dS/m normal, >4 dS/m saline
- **Organic Carbon**: >0.75% good, <0.5% low
- **N-P-K**: Available status (low/medium/high)

**Fertilizer Recommendation:**
- Use Soil Health Card recommendation
- Adjust for crop, variety, yield target
- Split N application (basal + top dress)
- Use micronutrients if deficient (Zn, Fe, B)
''';

  static String _dripIrrigationContent() => '''
**Drip Irrigation Complete Guide:**

**Components:**
- Main line, sub-main, laterals (12-16mm)
- Emitters: 2-4 L/hr (online/inline)
- Filters: Sand + screen (mandatory)
- Fertilizer tank (venturi/injector)

**Design:**
- Lateral spacing: 1.2-1.5m (row crops), 2-3m (orchards)
- Emitter spacing: 30-60cm based on crop
- Pressure: 1-1.5 kg/cm² at emitter

**Subsidy (PMKSY-PDMC):**
- Small/marginal: 55% (max ₹55,000/ha)
- Other farmers: 45% (max ₹45,000/ha)
- Apply through state agriculture portal

**Maintenance:**
- Daily: Check filter, pressure
- Weekly: Flush laterals (open end caps)
- Monthly: Clean screen filter, check emitters
- Seasonal: Acid treatment (0.1% HCl) for salt buildup

**Crops Benefited:** Cotton, sugarcane, banana, vegetables, orchards
''';

  static String _rainwaterHarvestingContent() => '''
**Farm Pond Construction:**

**Site Selection:**
- Lowest point of field
- Impermeable soil (clay) or line with HDPE
- Away from contamination sources

**Design:**
- Size: 0.5-2% of farm area
- Depth: 3-5m (reduce evaporation)
- Side slope: 1.5:1 or 2:1
- Inlet/outlet with silt trap

**Cost & Support:**
- ₹2-5 lakhs per hectare pond
- **MGNREGA**: Full labor cost covered
- **PMKSY**: 50% material cost
- **State schemes**: Additional subsidies

**Water Management:**
- Desilt every 2-3 years
- Grow grass on bunds (prevent erosion)
- Fish culture for additional income
- Use for protective irrigation only
''';

  static String _mulchingContent() => '''
**Mulching Techniques:**

**Types:**
1. **Organic**: Straw, dry leaves, grass clippings (5-10cm thick)
2. **Plastic**: Black/white/silver (25-50 micron)
3. **Living**: Cover crops (cowpea, cluster bean)

**Application:**
- After sowing/transplanting, before weeds emerge
- Leave 5cm gap around plant stem
- Organic: Replenish as it decomposes
- Plastic: Remove after harvest (recycle)

**Benefits:**
- Water saving: 30-50% less irrigation
- Weed control: 80-90% reduction
- Temperature: 3-5°C cooler in summer
- Soil health: Organic mulch adds carbon

**Crop-specific:**
- Cotton: Black plastic (early warming)
- Tomato: Silver plastic (aphid repellent)
- Orchard: Organic (long-term)
''';

  static String _deficitIrrigationContent() => '''
**Deficit Irrigation for Cotton:**

**Principle:**
- Apply water < full ETc during non-critical stages
- Critical stages: Squaring, flowering, boll development
- Non-critical: Vegetative, boll maturation

**Schedule:**
- **Vegetative (0-60 DAS)**: 60% ETc (saves 30% water)
- **Squaring-Flowering (60-100 DAS)**: 100% ETc (full)
- **Boll Development (100-140 DAS)**: 100% ETc (full)
- **Maturation (140+ DAS)**: 50% ETc

**Results:**
- Water saving: 25-30%
- Yield loss: <5% (if timed correctly)
- Fiber quality: Improved (less water = stronger fiber)

**Monitoring:**
- Use soil moisture sensor or feel method
- Leaf water potential: -1.5 to -2.0 MPa safe
''';

  // Crop Protection Content
  static String _ipmCottonContent() => '''
**IPM for Cotton - Complete Package:**

**Monitoring (Weekly):**
- Pheromone traps: 5/ha for pink bollworm, 2/ha for helicoverpa
- Scout 20 plants/acre for eggs, larvae, damage
- Record in IPM register

**Cultural Practices:**
- Destroy crop residues (pink bollworm overwintering)
- Crop rotation with non-host (cereals, legumes)
- Timely sowing (avoid late = high pest pressure)
- Resistant varieties (Bt cotton + refugia)

**Biological Control:**
- Release Trichogramma (50,000/ha/week) for bollworm eggs
- Conserve ladybird beetles, spiders, chrysoperla
- Spray neem oil 3% (preventive)

**Chemical (Only when ETL crossed):**
- **Pink bollworm**: ETL = 8 moths/trap/night or 10% damaged bolls
  - Emamectin benzoate 5% SG @ 200g/ha
- **Helicoverpa**: ETL = 5% damaged squares/bolls
  - Chlorantraniliprole 18.5% SC @ 150ml/ha
- **Sucking pests**: ETL = 50/leaf (aphid), 2/leaf (whitefly)
  - Diafenthiuron 50% WP @ 600g/ha

**Resistance Management:**
- Rotate MoA groups
- Max 2 sprays same group/season
- Maintain 20% non-Bt refugia
''';

  static String _biopesticidesContent() => '''
**Bio-pesticides Application Guide:**

**1. Neem Oil (3% EC / 1500 ppm):**
- Dose: 3-5 ml/liter water
- Target: Sucking pests, caterpillars, mites
- Mode: Antifeedant, growth disruptor, oviposition deterrent
- Timing: Early morning/evening, repeat 10-15 days

**2. Bacillus thuringiensis (Bt) var. kurstaki:**
- Dose: 1-2 kg/ha (WP) or 1-2 lit/ha (SC)
- Target: Lepidopteran larvae (bollworm, spodoptera)
- Mode: Crystal protein toxin in alkaline gut
- Timing: Early instar (1st-2nd), evening spray

**3. NPV (Nucleopolyhedrovirus) - Helicoverpa:**
- Dose: 250-500 LE/ha (larval equivalents)
- Target: Helicoverpa armigera specifically
- Mode: Virus infection, liquefaction of larvae
- Add: 0.5% jaggery + 0.1% tinopal (UV protectant)

**4. Trichogramma (Egg Parasitoid):**
- Release: 50,000-100,000/ha/week
- Target: Bollworm, stem borer eggs
- Timing: Coincide with moth flight (pheromone trap)

**Advantages:**
- Safe for beneficials, pollinators
- No residue, no PHI
- Resistance management tool
- Organic certification compatible
''';

  static String _blastRiceContent() => '''
**Rice Blast Management:**

**Symptoms:**
- **Leaf blast**: Diamond-shaped lesions, gray center, brown margin
- **Node blast**: Blackened nodes, stem breakage
- **Neck blast**: Panicle base rot, white heads (unfilled grains)

**Integrated Management:**

**1. Resistant Varieties:**
- IR 64, Swarna Sub1, CR Dhan 205, MTU 1010
- Pyramided genes (Pi9 + Pi2 + Pi54)

**2. Seed Treatment:**
- Carbendazim 50% WP @ 2g/kg seed
- Or Tricyclazole 75% WP @ 0.6g/kg
- Or Pseudomonas fluorescens @ 10g/kg

**3. Nursery Management:**
- Thin sowing (avoid crowding)
- Drain water at disease onset
- Spray Tricyclazole @ 0.06% if needed

**4. Main Field Sprays:**
- **Tillering**: Tricyclazole 75% WP @ 0.6g/l or Isoprothiolane 40% EC @ 1.5ml/l
- **Panicle initiation**: Same (critical timing)
- **Repeat**: 15 days if weather favorable (rain, humidity >90%)

**5. Nutrient Management:**
- Avoid excess N (split: 50% basal, 25% tillering, 25% PI)
- Apply Si (silica) @ 500kg/ha - strengthens cell walls
- K (potash) adequate - reduces susceptibility
''';

  static String _fallArmywormContent() => '''
**Fall Armyworm (FAW) in Maize:**

**Identification:**
- Larva: Inverted "Y" on head, 4 dots in square on 2nd last segment
- Adult: White hindwing, dark forewing with white spot
- Eggs: 100-200 in masses, covered with scales

**Monitoring:**
- Pheromone traps: 4-5/ha (lure: 97:3 Z9-14:Ac / Z11-16:Ac)
- Scout 20 plants/plot, check whorl, tassel, ear

**Action Thresholds:**
- Early whorl: 20% plants with damage
- Late whorl: 10% plants with damage
- Tassel/ear: 5% plants with damage

**Control Measures:**

**1. Cultural:**
- Early planting (avoid peak population)
- Intercrop with legumes (cowpea, soybean)
- Remove alternate hosts (grasses)

**2. Biological:**
- Release Telenomus remus (egg parasitoid) @ 50,000/ha
- Spray Metarhizium anisopliae @ 5g/l
- Neem oil 3% @ 5ml/l (early instar)

**3. Chemical (Rotate MoA):**
- **Emamectin benzoate 5% SG** @ 200g/ha (Group 6)
- **Spinetoram 11.7% SC** @ 170ml/ha (Group 5)
- **Chlorantraniliprole 18.5% SC** @ 150ml/ha (Group 28)
- **Spinosad 45% SC** @ 160ml/ha (Group 5)

**Key:** Apply at early instar (1st-2nd), target whorl/tassel
''';

  // Crop Practices Content
  static String _sriRiceContent() => '''
**SRI (System of Rice Intensification) - Step by Step:**

**1. Nursery (12-14 days only!):**
- Raised bed (1m wide, 10-15cm high)
- Soil: FYM + soil (1:1), pre-germinated seeds
- Sow thin: 5-7 kg/ha (vs 20-25 kg conventional)
- Shade net for 5-7 days

**2. Transplanting (Critical):**
- **Age**: 12-14 days (2-3 leaf stage)
- **Spacing**: 25cm x 25cm (single seedling/hill)
- **Depth**: Shallow (1-2cm), roots horizontal
- **Time**: Morning/evening, avoid hot sun

**3. Water Management:**
- **No continuous flooding!**
- Alternate wetting-drying: 2-3cm water → dry to hairline cracks → re-irrigate
- Saves 30-40% water
- Improves root growth, soil aeration

**4. Weed Management:**
- **Cono-weeder**: 7-10 days after transplanting, then every 7-10 days
- Rotary motion incorporates weeds, aerates soil
- 2-3 passes between rows
- Labor: 25-30 man-days/ha (vs 10-15 herbicide)

**5. Nutrient Management:**
- FYM/Compost: 10-12 tons/ha basal
- Green manure (dhaincha) incorporated before transplanting
- Reduced chemical fertilizer (50-75% of recommended)

**Results:**
- Yield: 6-8 t/ha (vs 4-5 t conventional)
- Water saving: 30-40%
- Seed saving: 80%
- Root volume: 3-5x larger

**Challenges:**
- Labor intensive (weeding)
- Needs level field
- Not suitable for deep water areas
''';

  static String _hdpCottonContent() => '''
**High Density Planting (HDP) in Cotton:**

**Spacing Options:**
- **60cm x 10cm** = 1,66,666 plants/ha (1.67 lakh)
- **45cm x 15cm** = 1,48,148 plants/ha (1.48 lakh)
- **45cm x 10cm** = 2,22,222 plants/ha (2.22 lakh) - for very early varieties

**Variety Selection:**
- Short duration (140-150 days): RCH 659, JKCH 1947, Ajeet 155
- Compact, determinate growth habit
- Synchronous boll opening

**Package of Practices:**
1. **Land prep**: Fine tilth, BBF system preferred
2. **Sowing**: Precision planter or dibbling
3. **Fertilizer**: 120:60:60 NPK kg/ha (25% higher N)
3. **Growth regulators**: Mepiquat chloride @ 1.25L/ha (2 sprays)
4. **Defoliation**: Thidiazuron @ 150g/ha for mechanical harvest

**Advantages:**
- Early maturity (130-140 days vs 160-180)
- Suitable for mechanical harvesting
- 20-25% higher yield
- Escapes late-season pests (pink bollworm)
- Better fiber quality (uniform boll opening)

**Economics:**
- Seed cost: 2-3x conventional (but 1/3 spacing)
- Total cost: ~15% higher
- Net profit: 30-40% higher

**Best for:** Irrigated, early sown (May), mechanized farms
''';

  static String _intercropCottonPigeonpeaContent() => '''
**Cotton + Pigeonpea Intercropping (6:2 Ratio):**

**Layout:**
- 6 rows cotton (90cm spacing) : 2 rows pigeonpea (180cm spacing)
- Or 4:2 for wider cotton spacing
- Pigeonpea on border/between cotton blocks

**Varieties:**
- Cotton: Medium duration (160-170 days)
- Pigeonpea: Medium-late (160-180 days) - ICPL 87119, ICPH 2740

**Benefits:**
- **Nitrogen fixation**: 40-60 kg N/ha from pigeonpea
- **Pest reduction**: Pigeonpea attracts beneficials, disrupts cotton pests
- **Risk distribution**: Two crops, different markets
- **Additional income**: 8-10 q/ha pigeonpea (₹40,000-50,000/ha)

**Management:**
- Cotton fertilizer: 100% recommended
- Pigeonpea: 20:40:20 NPK kg/ha (starter N only)
- Weed control: Separate for each crop
- Harvest: Pigeonpea after cotton (Jan-Feb)

**Economics (per ha):**
- Cotton: 25 q × ₹6000 = ₹1,50,000
- Pigeonpea: 9 q × ₹6500 = ₹58,500
- **Total: ₹2,08,500** (vs ₹1,50,000 sole cotton)
- **Net gain: ~₹50,000/ha**
''';

  static String _bbfSoybeanContent() => '''
**Broad Bed Furrow (BBF) for Soybean:**

**Bed Configuration:**
- Bed width: 1.2m (top) / 1.5m (base)
- Furrow: 30cm wide, 15-20cm deep
- 2 rows on bed (30cm x 5cm spacing)
- Slope: 0.1-0.2% along furrow

**Why BBF for Soybean?**
- Soybean sensitive to waterlogging (root rot, yellowing)
- Heavy black soils (Vertisols) drain poorly
- BBF provides: Drainage + Aeration + Moisture retention

**Yield Advantage:**
- 15-20% higher in heavy soils
- Reduces root rot, collar rot incidence
- Better nodulation (rhizobium needs oxygen)

**Implementation:**
1. **BBF Maker**: Tractor-drawn (3-point linkage)
2. **Timing**: After pre-monsoon shower, before sowing
3. **Sowing**: Seed drill on bed (2 rows)
4. **Fertilizer**: Placed below seed (2-3cm side, 2-3cm deep)

**Cost:**
- BBF maker rental: ₹400-600/hour
- Time: 2-3 hours/hectare
- Total extra cost: ~₹1,500/ha
- **ROI: 300-400%** (yield gain 3-5 q/ha)

**Best for:** Black cotton soils, high rainfall areas, flat lands
''';

  // Post-Harvest Content
  static String _grainStorageContent() => '''
**Scientific Grain Storage:**

**Pre-storage:**
1. **Clean**: Remove trash, broken grains, insects
2. **Dry**: Sun dry to 12-14% moisture (wheat/rice), 10-12% (pulses)
3. **Grade**: Separate by variety, quality

**Storage Structures:**

**1. Hermetic (Best for small farmers):**
- **PICS bags** (Purdue Improved Crop Storage): 3-layer plastic
- Capacity: 50-100kg, Cost: ₹100-200/bag
- No chemical needed, 2+ years storage
- **Super Grain Bags**, **ZeroFly bags** (insecticide incorporated)

**2. Metal Bins (Community/large):**
- Galvanized steel, 1-50 ton capacity
- Aeration system, temperature monitoring
- Phosphine fumigation capability

**3. Warehouses (FCI/CWC/SWC):**
- Scientific storage, insured
- Negotiable warehouse receipts (loan against produce)

**Fumigation (for non-hermetic):**
- **Aluminum phosphide**: 3 tablets/ton (3g each)
- Exposure: 5-7 days, temp >15°C
- Ventilate 24h before use
- **Safety**: Phosphine gas highly toxic - certified operator only

**Monitoring:**
- Check monthly: moisture, temperature, insects
- Probe sampling from top, middle, bottom
- Insect trap: 2-3/ton (pitfall/trap)

**Loss Prevention Checklist:**
✅ Dry to safe moisture
✅ Clean structure
✅ Hermetic or fumigated
✅ Elevated floor (pallets)
✅ Away from walls (30cm)
✅ Regular monitoring
''';

  static String _onionStorageContent() => '''
**Onion Storage Structure (Low-cost Ventilated):**

**Why Special Storage?**
- Onions respire, release heat/moisture
- Sprouting, rotting, weight loss in closed spaces
- Traditional storage loses 30-40%

**Structure Design (50-ton capacity):**
- **Dimensions**: 10m x 5m x 3m (LxWxH)
- **Frame**: Bamboo/wood/steel pipe
- **Walls**: Plastic mesh (2mm) / bamboo matting - all 4 sides
- **Roof**: Thatched / agro-shade net (50%) - rain protection + ventilation
- **Floor**: Raised 30cm, bamboo slats / wire mesh
- **Orientation**: Long axis East-West (cross ventilation)

**Pre-storage Curing (CRITICAL):**
1. Field dry 3-5 days (tops dry)
2. Shade cure 7-10 days (single layer)
3. Remove tops (leave 2cm neck), roots
4. Grade: Remove damaged, diseased, doubles
4. **Only fully cured onions in storage!**

**Storage Management:**
- Stack in single layer on floor (max 30cm depth)
- Or ventilated crates (50cm high, stackable)
- Monthly: Remove sprouted/rotten
- **Temperature**: 25-30°C ideal, avoid >35°C
- **Humidity**: 65-75% (dry climate natural)

**Economics:**
- Structure cost: ₹50,000-1 lakh
- Losses: <5% (vs 30-40% traditional)
- Price advantage: Sell in off-season (Oct-Jan) at 2-3x harvest price
- **Net benefit: ₹2-3 lakhs/season for 50-ton**
''';

  static String _tomatoProcessingContent() => '''
**Tomato Value Addition (Puree & Powder):**

**Why Process?**
- Glut season (Dec-Feb): ₹2-5/kg farm gate
- Off-season: ₹30-60/kg
- Transport: 80% cost reduction (water removed)
- Shelf life: 12-18 months vs 7-10 days fresh

**1. Tomato Puree (6-7° Brix concentrate):**

**Process:**
1. Wash → Sort → Blanch (90°C, 2 min) → Peel
2. Pulp (0.5-1mm sieve) → Concentrate (vacuum evaporator 60-70°C)
3. Sterilize (95°C, 30 sec) → Aseptic fill (bag-in-box / cans)
4. Cool → Label → Store

**Yield**: 100kg tomato → 15-18kg puree (6.5x concentration)
**Equipment**: Pulper, vacuum pan, sterilizer, filler (₹5-10 lakhs)

**2. Spray-dried Tomato Powder:**

**Process:**
1. Pulp → Pre-concentrate (25° Brix)
2. Spray dryer (inlet 180°C, outlet 90°C)
3. Collect powder (3-5% moisture)
4. Pack in aluminum laminate pouches

**Yield**: 100kg tomato → 6-8kg powder (12-15x concentration)
**Equipment**: Spray dryer (₹15-25 lakhs)

**Economics (Small Unit - 500kg/day tomato):**

| Product | Investment | Operating Cost | Sale Price | Margin |
|---------|------------|----------------|------------|--------|
| Puree | ₹8 lakhs | ₹12/kg | ₹45/kg | 65% |
| Powder | ₹20 lakhs | ₹60/kg | ₹180/kg | 60% |

**Marketing:**
- B2B: Sauce/ketchup manufacturers, restaurants
- B2C: Retail pouches (100g, 500g)
- Export: Gulf, SE Asia (powder)
- **FPO/Group investment recommended**
''';

  // Mechanization Content
  static String _chcContent() => '''
**Custom Hiring Center (CHC) Setup Guide:**

**What is CHC?**
- Village-level machinery bank
- Owned by FPO/SHG/Cooperative
- Rents equipment to member farmers at subsidized rates

**Eligible Machinery (SMAM Subsidy):**
| Machine | Cost (₹) | Subsidy (40-50%) | Member Rate/hr |
|---------|----------|------------------|----------------|
| Tractor (35-50 HP) | 6-8 lakhs | 50% | ₹400-600 |
| Rotavator | 1-1.5 lakhs | 50% | ₹300-400 |
| Multi-crop Thresher | 2-3 lakhs | 40% | ₹500-800 |
| Seed Drill | 50-80k | 50% | ₹200-300 |
| Power Weeder | 30-50k | 50% | ₹150-200 |
| Reaper/Binder | 1.5-2.5 lakhs | 40% | ₹800-1200 |

**Formation Steps:**
1. **Group**: 10-20 farmers (FPO/SHG/Coop)
2. **Register**: Society/Company/FPO
3. **DPR**: Detailed Project Report (machinery, economics)
4. **Apply**: State agriculture dept / SMAM portal
5. **Purchase**: After approval, through authorized dealers
6. **Operate**: Hire manager, maintain logbook, service schedule

**Economics (Typical 5-machine CHC):**
- Investment: ₹15-20 lakhs (group share ₹3-4 lakhs after subsidy)
- Annual revenue: ₹15-25 lakhs
- Operating cost: ₹5-8 lakhs
- **Net surplus: ₹8-15 lakhs/year**
- Distributed as dividend or reinvested

**Key Success Factors:**
- Dedicated manager (salary + commission)
- Online booking app / WhatsApp group
- Preventive maintenance schedule
- Transparent pricing, member priority
- Insurance for all machines
''';

  static String _droneSprayingContent() => '''
**Agricultural Drone Spraying:**

**Regulations (India - DGCA):**
- **Drone**: ≤25kg (micro/small category)
- **Operator**: Remote Pilot Certificate (RPC) - 5-day training
- **Registration**: Unique Identification Number (UIN)
- **Permission**: Digital Sky Platform (NPNT - No Permission No Takeoff)
- **Insurance**: Third-party liability mandatory

**Drone Specs (Typical Agri):**
- Payload: 10-20 liters
- Flight time: 10-15 min (10L) / 20-25 min (20L)
- Coverage: 1 acre / 5-7 min (10L) / 10-12 min (20L)
- Spray width: 3-5m
- Droplet size: 50-200 micron (adjustable)
- Battery: 2-3 sets for continuous operation

**Applications:**
- Pesticides, fungicides, herbicides
- Water-soluble fertilizers (urea, DAP, micronutrients)
- Growth regulators, bio-stimulants
- Seeding (rice, cover crops)

**Advantages:**
- **Water**: 90% less (10L vs 200L/acre)
- **Time**: 95% less (5 min vs 2 hours)
- **Labor**: Operator only (vs 3-4 persons)
- **Safety**: Zero operator exposure
- **Precision**: Uniform, adjustable rate
- **Access**: Wet fields, tall crops, hilly terrain

**Cost Models:**
1. **Service Provider**: ₹300-500/acre (most common)
2. **Own Drone**: ₹5-8 lakhs (drone+batteries+charger+training)
3. **FPO/CHC Model**: Group ownership, member rates

**Crops Proven:**
- Cotton, rice, wheat, maize, soybean
- Sugarcane, banana, grapes, pomegranate
- Vegetables (chili, tomato, brinjal)

**Challenges:**
- Battery life in heat
- Wind >15 km/h limits operation
- Skilled operator shortage
- Initial cost barrier
''';

  // Climate Resilience Content
  static String _contingencyPlanningContent() => '''
**Contingency Crop Planning for Delayed Monsoon:**

**Trigger Points:**
- **Normal onset**: June 1-7 (Mumbai region)
- **Delayed**: >June 15 (2 weeks late)
- **Severely delayed**: >June 30 (1 month late)

**Decision Matrix:**

| Delay | Action | Crops to Switch |
|-------|--------|-----------------|
| **1-2 weeks** | Short-duration varieties | Rice: 100-110 day (Sahyadri, Karjat-3) |
| | Reduce area under long-duration | Cotton: 140-150 day (RCH 659, JKCH 1947) |
| | | Soybean: 90-100 day (JS 9560, MACS 1460) |
| **2-4 weeks** | Switch to drought-tolerant | **Millets**: Pearl millet (80-85 day), Finger millet |
| | Reduce water-intensive crops | **Pulses**: Pigeonpea (120 day), Green gram (65-70 day) |
| | | **Oilseeds**: Castor (120 day), Niger (90 day) |
| **>1 month** | Fodder / catch crops | **Fodder**: Sorghum (MP Chari), Maize (African Tall) |
| | Soil conservation | **Green manure**: Dhaincha (incorporate at 45 days) |
| | | **Cover crops**: Cowpea, Cluster bean |

**State Contingency Plans (Maharashtra):**
- **Kharif**: District-wise plans on MahaAgri portal
- **Seed availability**: Mahabeej, NSC, state seed corp
- **Advisory**: Weekly SMS/WhatsApp from KVK, IMD

**Farmer Action Checklist:**
- [ ] Monitor monsoon forecast (IMD, Skymet)
- [ ] Identify alternative varieties/seeds
- [ ] Pre-arrange seed supply (local dealer)
- [ ] Prepare land for quick sowing
- [ ] Arrange protective irrigation (if available)
- [ ] Join farmer WhatsApp group for alerts
''';

  static String _heatStressWheatContent() => '''
**Terminal Heat Stress Management in Wheat:**

**Problem:**
- Temperature >35°C during grain filling (March)
- Reduces grain weight 20-40%
- Shriveled grains, low test weight
- Increasing frequency due to climate change

**Strategies:**

**1. Timely Sowing (MOST IMPORTANT):**
- **Optimal**: Nov 1-15 (North India), Nov 15-30 (Central)
- **Late sowing penalty**: 30-50 kg/ha/day delay after Nov 30
- **Zero-till** after rice: Saves 7-10 days

**2. Heat-Tolerant Varieties:**
| Variety | Duration | Heat Tolerance | Yield Potential |
|---------|----------|----------------|-----------------|
| HD 3086 | 135-140d | High | 5.5-6.0 t/ha |
| DBW 187 | 130-135d | High | 5.5-6.0 t/ha |
| HD 3226 | 135-140d | Very High | 5.0-5.5 t/ha |
| PBW 725 | 135-140d | High | 5.5-6.0 t/ha |
| WH 1105 | 130-135d | High | 5.0-5.5 t/ha |

**3. Agronomic Practices:**
- **Irrigation**: Light irrigation at grain fill (if >35°C forecast)
- **Potassium**: Foliar KNO3 (1%) at booting + grain fill - osmotic protection
- **Selenium**: 10g/ha foliar - antioxidant
- **Mulching**: Straw mulch in furrow - reduces soil temp 2-3°C

**4. Nutrient Management:**
- Split N: 50% basal, 25% CRI, 25% jointing (avoid late N)
- Adequate P, K - root growth, water uptake
- Zn, B foliar - pollen viability under heat

**Monitoring:**
- IMD heat wave alerts (orange/red warning)
- Canopy temperature (infrared thermometer)
- If canopy >32°C at afternoon → irrigate
''';

  // Marketing Content
  static String _enamContent() => '''
**e-NAM (National Agriculture Market) - Complete Guide:**

**What is e-NAM?**
- Pan-India electronic trading portal
- 1000+ mandis across 18 states + 3 UTs
- Connects farmers to buyers nationwide
- Transparent auction, online payment

**Registration (Free):**
1. **Farmer**: e-NAM portal / mobile app / CSC
2. **Documents**: Aadhaar, bank passbook, land record (7/12), mobile
3. **Verification**: Mandi official verifies (1-2 days)
4. **Login**: Get credentials, start selling

**Selling Process:**
1. **Bring produce** to e-NAM mandi (grading/sorting facility available)
2. **Quality assaying** (mandi lab - free/nominal)
3. **Lot creation** on portal (quantity, grade, base price)
3. **Live auction** (typically 10 AM - 1 PM)
4. **Bid acceptance** (highest bid > reserve price)
5. **Payment**: Online to bank account (T+1 day)
6. **Delivery**: Buyer collects or arranges transport

**Benefits:**
- **Price discovery**: Multiple buyers compete
- **No middleman**: Direct farmer-buyer
- **Transparent**: All bids visible
- **Timely payment**: Online, secured
- **Wider market**: Sell to any mandi on platform

**Crops Covered:**
- Food grains, pulses, oilseeds, spices, cotton, fruits, vegetables
- 150+ commodities notified

**Support:**
- e-NAM helpline: 1800-270-0224
- Mandi e-NAM officer
- CSC (Common Service Center) assistance
''';

  static String _fpoContent() => '''
**Farmer Producer Organization (FPO) - Formation & Benefits:**

**What is FPO?**
- Collective of 100+ farmers (shareholders)
- Registered as Producer Company (Companies Act) or Cooperative
- Business entity for collective input purchase & output marketing

**Formation Process:**
1. **Mobilize**: 100+ farmers (50% small/marginal)
2. **Promoting Institution**: NABARD, SFAC, State govt, NGO
3. **Register**: Producer Company (MCA) - ₹15-20k cost
3. **Business Plan**: Input supply, output marketing, processing
4. **Capital**: Member shares (₹1000-5000 each) + Govt grant
5. **License**: GST, FSSAI (if processing), seed/fertilizer license

**Government Support (SFAC/NABARD/State):**
- **Equity Grant**: Up to ₹15 lakhs (matching member equity)
- **Credit Guarantee**: Up to ₹2 crore (CGTSMSE)
- **Training**: Capacity building (SFAC/MANAGE)
- **Infrastructure**: Processing, storage (MIDH/RKVY)

**Business Activities:**

| Activity | Benefit |
|----------|---------|
| **Collective Input Purchase** | 15-20% cheaper (bulk, direct from mfr) |
| **Collective Marketing** | 10-15% better price (bulk, direct to buyer) |
| **Custom Hiring Center** | Machinery at 30-50% lower rate |
| **Primary Processing** | Dal mill, oil expander, grader - value addition |
| **Quality Input Supply** | Certified seeds, genuine agrochemicals |
| **Credit Access** | Bank linkage, lower interest |

**Success Factors:**
- Professional CEO/Manager (not farmer-run daily ops)
- Transparent accounting, regular audits
- Member engagement (AGM, dividends)
- Market linkage (contracts, export)
- Diversified revenue streams

**Maharashtra Support:**
- **Maharashtra FPO Policy**: Additional grants
- **MAHA-FPO Portal**: Registration, monitoring
- **ATMA/KVK**: Technical support
''';

  // Government Schemes Content
  static String _pmkisanContent() => '''
**PM-KISAN (Pradhan Mantri Kisan Samman Nidhi):**

**Benefit:**
- ₹6,000/year per farmer family
- 3 installments of ₹2,000 each (Apr-Jul, Aug-Nov, Dec-Mar)
- Direct Bank Transfer (DBT) to Aadhaar-linked account

**Eligibility:**
- All landholding farmer families (any size)
- **Excluded**: Institutional landholders, income tax payees (last FY), professionals (doctors, engineers, lawyers), pensioners >₹10k/month

**Registration (Free):**
1. **Online**: pmkisan.gov.in → "New Farmer Registration"
2. **CSC**: Nearest Common Service Center
3. **App**: PM-KISAN mobile app
4. **Offline**: Patwari / Revenue officer / Agriculture officer

**Documents:**
- Aadhaar card (mandatory)
- Bank account passbook (Aadhaar-linked)
- Land ownership document (7/12 extract, khatauni)
- Mobile number (for OTP)

**Status Check:**
- pmkisan.gov.in → "Beneficiary Status"
- Enter Aadhaar / Account / Mobile
- Shows installment history, pending issues

**Common Issues & Fixes:**
| Issue | Solution |
|-------|----------|
| Aadhaar mismatch | Update at CSC / bank |
| Account not linked | Visit bank with Aadhaar |
| Land record not found | Update with revenue dept |
| Installment not received | Check status, raise grievance |

**Grievance Redressal:**
- PM-KISAN Helpdesk: 155261 / 1800-115-526
- Email: pmkisan-ict@gov.in
- State nodal officer
''';

  static String _pmfbyContent() => '''
**PMFBY (Pradhan Mantri Fasal Bima Yojana):**

**Premium Rates (Farmer Share):**
- **Kharif crops**: 2% of sum insured
- **Rabi crops**: 1.5% of sum insured
- **Commercial/Horticulture**: 5% of sum insured
- **Rest paid by Govt** (Central + State 50:50)

**Coverage:**
1. **Yield Loss**: Based on Crop Cutting Experiments (CCE)
2. **Prevented Sowing**: Up to 25% sum insured (if >75% area unsown)
3. **Mid-season Adversity**: Up to 25% (flood, drought, hailstorm)
4. **Post-Harvest Loss**: Up to 14 days (cyclone, unseasonal rain in field)

**Sum Insured:**
- **Scale of Finance** (district-level, per hectare)
- Or **Actual Cost of Cultivation** (whichever higher)
- Covers input costs + labor + land rent

**Enrollment:**
- **Loanee farmers**: Automatic through bank (mandatory)
- **Non-loanee**: Voluntary - through bank / CSC / insurance company / PMFBY portal
- **Documents**: Aadhaar, land record, bank passbook, sowing certificate

**Cutoff Dates (Maharashtra):**
- **Kharif**: July 15 (extended to July 31 sometimes)
- **Rabi**: December 15

**Claim Process:**
1. **Yield loss**: Automatic via CCE (no claim form)
2. **Other events**: Report within 72h → Joint inspection → Claim
3. **Payment**: Direct to bank account (T+30 days)

**Key Tips:**
- Enroll EVERY season (not automatic for non-loanee)
- Keep sowing certificate (revenue/agri officer)
- Report localized calamity (hail, flood) within 72h
- Check claim status: pmfby.gov.in

**Common Myths Busted:**
❌ "Only for loanee farmers" → ✅ Non-loanee can enroll voluntarily
❌ "Premium too high" → ✅ Farmer pays only 1.5-2%
❌ "Claims rejected" → ✅ 90%+ claims paid if docs correct
''';

  static String _soilHealthCardContent() => '''
**Soil Health Card Scheme:**

**What You Get:**
- Free soil test every 2 years
- 12 parameters: pH, EC, OC, N, P, K, S, Zn, Fe, Cu, Mn, B
- Fertilizer recommendation for 3 crops
- Soil health status (deficient/sufficient/excess)

**Process:**
1. **Sample Collection**: Agriculture officer / KVK / authorized lab
   - You can also collect (see soil testing tip)
2. **Testing**: At designated lab (15-30 days)
3. **Card Generation**: Online portal (soilhealth.dac.gov.in)
4. **Distribution**: Through agriculture department / KVK / SMS

**Card Contains:**
- Farmer details, GPS coordinates of field
- Soil test results (current + previous)
- Fertilizer recommendation (N-P-K-S-micros) for 3 crops
- Soil amendment recommendation (lime/gypsum)
- Organic matter management advice

**Using the Recommendation:**
- Follow crop-specific dose
- Adjust for your variety, target yield
- Split N as recommended
- Apply micros as soil application (not foliar for Zn, Fe)
- Re-test after 2 years

**Digital Access:**
- **Portal**: soilhealth.dac.gov.in
- **App**: "Soil Health Card" (Play Store)
- **SMS**: Register mobile for alerts
- **Print**: At agriculture office / CSC

**Benefits:**
- **Saves money**: Avoid excess fertilizer (avg ₹3,000-5,000/ha saved)
- **Better yield**: Balanced nutrition
- **Soil health**: Long-term sustainability
- **Environment**: Less runoff, pollution

**Your Right:**
- Demand free testing (it's your entitlement)
- Get card in local language
- Ask for explanation from ADO/VAO
- Use for PM-KISAN, PMFBY, KCC linkages
''';
}

class FarmingTip {
  final String id;
  final String title;
  final String category;
  final String subcategory;
  final String description;
  final String detailedContent;
  final IconData icon;
  final Color color;
  final String difficulty;
  final String season;
  final String cost;
  final List<String> tags;
  final String? imageUrl;
  final String? videoUrl;

  FarmingTip({
    required this.id,
    required this.title,
    required this.category,
    required this.subcategory,
    required this.description,
    required this.detailedContent,
    required this.icon,
    required this.color,
    required this.difficulty,
    required this.season,
    required this.cost,
    required this.tags,
    this.imageUrl,
    this.videoUrl,
  });
}