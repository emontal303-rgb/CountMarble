import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/math/marble_calculator.dart';
import '../../core/repositories/erp_repository.dart';
import '../../core/security/rbac_service.dart';

class ItemsMenuView extends ConsumerStatefulWidget {
  const ItemsMenuView({super.key});

  @override
  ConsumerState<ItemsMenuView> createState() => _ItemsMenuViewState();
}

class _ItemsMenuViewState extends ConsumerState<ItemsMenuView> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final erp = ref.watch(erpRepositoryProvider);
    final rbac = ref.watch(rbacProvider);
    final filtered = erp.items.where((i) => (i['name'] as String).contains(_search)).toList();

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'ابحث عن صنف رخام أو جرانيت...',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              const SizedBox(width: 12),
              if (rbac.canEdit('items'))
                FilledButton.icon(
                  onPressed: () => _openItemDialog(context),
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة صنف'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('لا توجد أصناف مسجلة بعد — اضغط "إضافة صنف" لبدء منيو الرخام.'))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final item = filtered[i];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.layers_rounded)),
                          title: Text('${item['name']} (${item['category_key']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            'الوحدة: ${item['unit_type']}'
                            '${rbac.canViewCostPrice ? '  |  التكلفة: ${item['cost_price']} ج.م' : ''}'
                            '${rbac.canViewSellPrice ? '  |  البيع: ${item['sell_price']} ج.م' : ''}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (rbac.canEdit('items'))
                                IconButton(icon: const Icon(Icons.edit), onPressed: () => _openItemDialog(context, existing: item)),
                              if (rbac.canDelete('items'))
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => ref.read(erpRepositoryProvider.notifier).deleteItem(item['id'] as String),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openItemDialog(BuildContext context, {Map<String, dynamic>? existing}) async {
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final costCtrl = TextEditingController(text: existing?['cost_price']?.toString() ?? '');
    final sellCtrl = TextEditingController(text: existing?['sell_price']?.toString() ?? '');
    String cat = existing?['category_key'] ?? MarbleCategory.blocks.key;
    String unit = existing?['unit_type'] ?? 'm2';

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'إضافة صنف جديد للمنيو' : 'تعديل الصنف'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم الصنف (مثال: جلالة فص / تريستا)')),
              DropdownButtonFormField<String>(
                value: cat,
                decoration: const InputDecoration(labelText: 'القطاع'),
                items: MarbleCategory.values.map((c) => DropdownMenuItem(value: c.key, child: Text(c.labelAr))).toList(),
                onChanged: (v) => cat = v ?? cat,
              ),
              DropdownButtonFormField<String>(
                value: unit,
                decoration: const InputDecoration(labelText: 'وحدة القياس'),
                items: const [
                  DropdownMenuItem(value: 'm2', child: Text('متر مربع (م²)')),
                  DropdownMenuItem(value: 'm3', child: Text('متر مكعب (م³)')),
                  DropdownMenuItem(value: 'ton', child: Text('طن')),
                  DropdownMenuItem(value: 'piece', child: Text('قطعة')),
                ],
                onChanged: (v) => unit = v ?? unit,
              ),
              TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر التكلفة')),
              TextField(controller: sellCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر البيع')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await ref.read(erpRepositoryProvider.notifier).saveItem(
                    id: existing?['id'] as String?,
                    name: nameCtrl.text.trim(),
                    categoryKey: cat,
                    unitType: unit,
                    costPrice: double.tryParse(costCtrl.text) ?? 0,
                    sellPrice: double.tryParse(sellCtrl.text) ?? 0,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}
