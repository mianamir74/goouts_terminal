import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';

class ItemAvailabilityScreen extends StatefulWidget {
  const ItemAvailabilityScreen({super.key});

  @override
  State<ItemAvailabilityScreen> createState() => _ItemAvailabilityScreenState();
}

class _ItemAvailabilityScreenState extends State<ItemAvailabilityScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final menuService = context.watch<MenuService>();
    final categories = menuService.categories;

    final filtered = categories.map((cat) {
      final filteredItems = _search.isEmpty
          ? cat.items
          : cat.items.where((i) => i.name.toLowerCase().contains(_search.toLowerCase())).toList();
      return MapEntry(cat, filteredItems);
    }).where((e) => e.value.isNotEmpty || _search.isEmpty).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B3E),
      body: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Item Availability', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                    const Text('Toggle items off instantly — changes are live immediately for customers.',
                        style: TextStyle(color: Colors.white54, fontSize: 13)),
                  ],
                ),
                // Search
                SizedBox(
                  width: 280,
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: InputDecoration(
                      hintText: 'Search items...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Live indicator
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bolt, color: Color(0xFF10B981), size: 16),
                  SizedBox(width: 6),
                  Text('Changes go live instantly. No save button needed.',
                      style: TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: menuService.isLoading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF0392CA)))
                  : categories.isEmpty
                      ? const Center(child: Text('No menu items yet. Add items from the Menu screen.', style: TextStyle(color: Colors.white38)))
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final cat = filtered[i].key;
                            final items = filtered[i].value;
                            return _categorySection(cat, items);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categorySection(MenuCategory cat, List<MenuItem> items) {
    return Column(
      children: [
        // Category header with master toggle
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          margin: const EdgeInsets.only(bottom: 2),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
            border: Border(left: BorderSide(color: cat.available ? const Color(0xFF0392CA) : Colors.white24, width: 5)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cat.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    Text('${items.where((i) => i.available).length} of ${items.length} items available',
                        style: const TextStyle(color: Colors.white54, fontSize: 13)),
                  ],
                ),
              ),
              const Text('ENTIRE CATEGORY', style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 1)),
              const SizedBox(width: 12),
              Switch(
                value: cat.available,
                activeThumbColor: const Color(0xFF10B981),
                onChanged: (v) => context.read<MenuService>().toggleCategoryAvailability(cat.id, v),
              ),
            ],
          ),
        ),
        ...items.asMap().entries.map((e) {
          final item = e.value;
          final isLast = e.key == items.length - 1;
          return _itemRow(cat, item, isLast);
        }),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _itemRow(MenuCategory cat, MenuItem item, bool isLast) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: item.available ? const Color(0xFF1E293B).withValues(alpha: 0.6) : const Color(0xFF1E1E1E).withValues(alpha: 0.4),
        borderRadius: isLast
            ? const BorderRadius.only(bottomLeft: Radius.circular(12), bottomRight: Radius.circular(12))
            : BorderRadius.zero,
        border: const Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          // Item photo placeholder
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(8),
              image: item.imageUrl != null
                  ? DecorationImage(image: NetworkImage(item.imageUrl!), fit: BoxFit.cover)
                  : null,
            ),
            child: item.imageUrl == null ? const Icon(Icons.image_outlined, color: Colors.white24, size: 28) : null,
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: item.available ? Colors.white : Colors.white38)),
                Text('£${item.price.toStringAsFixed(2)}',
                    style: const TextStyle(color: Color(0xFF0392CA), fontSize: 15)),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: item.available
                        ? const Color(0xFF10B981).withValues(alpha: 0.1)
                        : Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    item.available ? 'Visible to customers' : 'Hidden from customers',
                    style: TextStyle(
                        color: item.available ? const Color(0xFF10B981) : Colors.red,
                        fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          Transform.scale(
            scale: 1.3,
            child: Switch(
              value: item.available,
              activeThumbColor: const Color(0xFF10B981),
              onChanged: (v) => context.read<MenuService>().toggleItemAvailability(cat.id, item.id, v),
            ),
          ),
        ],
      ),
    );
  }
}
