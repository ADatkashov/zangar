import 'package:material_ui/material_ui.dart';

import '../../catalog/catalog_api.dart';
import '../../catalog/service_editor_api.dart';
import '../../partners/partners_api.dart';
import '../../shell/unsaved_guard.dart';
import 'service_editor_screen.dart';

/// Opens the service editor (slots 054 create, 055 edit, 060 attributes) as a full page, guarded against losing input.
/// Resolves to true when something was saved.
Future<bool?> openServiceEditor(
  BuildContext context, {
  required ServiceEditorApi api,
  required CatalogApi catalog,
  PartnersApi? partners,
  String? serviceId,
  bool editable = true,
}) {
  final dirty = ValueNotifier<bool>(false);
  return Navigator.of(context)
      .push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => UnsavedChangesGuard(
            isDirty: () => dirty.value,
            child: Scaffold(
              body: SafeArea(
                child: ServiceEditorScreen(
                  api: api,
                  catalog: catalog,
                  partners: partners,
                  serviceId: serviceId,
                  editable: editable,
                  dirty: dirty,
                ),
              ),
            ),
          ),
        ),
      )
      .whenComplete(dirty.dispose);
}


