import 'package:flutter_riverpod/flutter_riverpod.dart';

class ModulePermission {
  final bool view;
  final bool edit;
  final bool delete;

  const ModulePermission({this.view = true, this.edit = false, this.delete = false});

  Map<String, dynamic> toJson() => {'view': view, 'edit': edit, 'delete': delete};

  factory ModulePermission.fromJson(Map<String, dynamic>? json) => ModulePermission(
        view: json?['view'] == true,
        edit: json?['edit'] == true,
        delete: json?['delete'] == true,
      );
}

class DevicePermissions {
  final bool isOwner;
  final Map<String, ModulePermission> modules;
  final bool canViewCostPrice;
  final bool canViewSellPrice;
  final bool canViewProfit;
  final bool canViewSupplierName;

  const DevicePermissions({
    this.isOwner = true,
    required this.modules,
    this.canViewCostPrice = true,
    this.canViewSellPrice = true,
    this.canViewProfit = true,
    this.canViewSupplierName = true,
  });

  factory DevicePermissions.ownerDefaults() => const DevicePermissions(
        isOwner: true,
        modules: {
          'dashboard': ModulePermission(view: true, edit: true, delete: true),
          'invoices': ModulePermission(view: true, edit: true, delete: true),
          'items': ModulePermission(view: true, edit: true, delete: true),
          'customers': ModulePermission(view: true, edit: true, delete: true),
          'suppliers': ModulePermission(view: true, edit: true, delete: true),
          'delivery': ModulePermission(view: true, edit: true, delete: true),
          'expenses': ModulePermission(view: true, edit: true, delete: true),
          'hr_payroll': ModulePermission(view: true, edit: true, delete: true),
          'reports': ModulePermission(view: true, edit: true, delete: true),
          'settings': ModulePermission(view: true, edit: true, delete: true),
        },
      );

  bool canView(String module) => isOwner || (modules[module]?.view ?? false);
  bool canEdit(String module) => isOwner || (modules[module]?.edit ?? false);
  bool canDelete(String module) => isOwner || (modules[module]?.delete ?? false);
}

final rbacProvider = StateProvider<DevicePermissions>((ref) => DevicePermissions.ownerDefaults());
