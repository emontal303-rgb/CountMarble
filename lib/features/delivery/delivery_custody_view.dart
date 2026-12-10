import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/repositories/erp_repository.dart';

class DeliveryCustodyView extends ConsumerWidget {
  const DeliveryCustodyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final erp = ref.watch(erpRepositoryProvider);
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('تتبع التسليم والتسلّم (بضاعة وخزينة)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              FilledButton.icon(
                onPressed: () => _addLogDialog(context, ref),
                icon: const Icon(Icons.add_task_rounded),
                label: const Text('إذن تسليم / تسلّم جديد'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: erp.deliveries.isEmpty
                ? const Center(child: Text('لا توجد أذون تسليم أو تسلّم بعد.'))
                : ListView.builder(
                    itemCount: erp.deliveries.length,
                    itemBuilder: (_, i) {
                      final d = erp.deliveries[i];
                      return Card(
                        child: ListTile(
                          leading: Icon(d['tracking_type'] == 'cash_custody' ? Icons.payments : Icons.local_shipping),
                          title: Text('${d['party_name']} — (${d['status']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('المسلّم: ${d['handed_over_by']}  ←  المستلم: ${d['received_by']}  |  الكمية: ${d['delivered_qty']} ${d['unit_label']}'),
                          trailing: Text((d['logged_at'] as String).substring(0, 10)),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _addLogDialog(BuildContext context, WidgetRef ref) async {
    String type = 'customer_delivery';
    String status = 'completed';
    final partyCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '0');
    final cashCtrl = TextEditingController(text: '0');
    final fromCtrl = TextEditingController();
    final toCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('توثيق إذن تسليم وتسلّم'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'نوع الحركة'),
                items: const [
                  DropdownMenuItem(value: 'customer_delivery', child: Text('تسليم بضاعة لعميل (صادر)')),
                  DropdownMenuItem(value: 'supplier_receive', child: Text('استلام خام من مورد (وارد)')),
                  DropdownMenuItem(value: 'cash_custody', child: Text('تسليم وتسلّم عهدة خزينة')),
                ],
                onChanged: (v) => type = v ?? type,
              ),
              TextField(controller: partyCtrl, decoration: const InputDecoration(labelText: 'العميل / المورد / الخزينة')),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية المسلمة (م² أو م³)')),
              TextField(controller: cashCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المبلغ النقدي (إن وجد)')),
              TextField(controller: fromCtrl, decoration: const InputDecoration(labelText: 'اسم المسلّم')),
              TextField(controller: toCtrl, decoration: const InputDecoration(labelText: 'اسم المستلم')),
              DropdownButtonFormField<String>(
                value: status,
                decoration: const InputDecoration(labelText: 'حالة التسليم'),
                items: const [
                  DropdownMenuItem(value: 'partial', child: Text('تسليم جزئي')),
                  DropdownMenuItem(value: 'completed', child: Text('تسليم كامل')),
                ],
                onChanged: (v) => status = v ?? status,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (partyCtrl.text.trim().isEmpty) return;
              await ref.read(erpRepositoryProvider.notifier).addDeliveryLog(
                    trackingType: type,
                    partyName: partyCtrl.text.trim(),
                    qty: double.tryParse(qtyCtrl.text) ?? 0,
                    cashAmount: double.tryParse(cashCtrl.text) ?? 0,
                    handedOverBy: fromCtrl.text.trim(),
                    receivedBy: toCtrl.text.trim(),
                    status: status,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('توثيق وحفظ'),
          ),
        ],
      ),
    );
  }
}
