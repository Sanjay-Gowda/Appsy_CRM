import 'package:material_ui/material_ui.dart';

class LeadsActionBar extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onAddLead;
  final VoidCallback? onImportCsv;
  final VoidCallback? onDownloadCsvTemplate;
  final Widget? sortControl;
  final bool isMobile;

  const LeadsActionBar({
    super.key,
    required this.searchController,
    required this.onSearchChanged,
    required this.onAddLead,
    this.onImportCsv,
    this.onDownloadCsvTemplate,
    this.sortControl,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search leads...',
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 12),
        if (!isMobile && sortControl != null) sortControl!,
        if (onImportCsv != null || onDownloadCsvTemplate != null) ...[
          const SizedBox(width: 12),
          PopupMenuButton<String>(
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'import',
                child: Text('Import CSV'),
              ),
              PopupMenuItem(
                value: 'template',
                child: Text('Download CSV Template'),
              ),
            ],
            onSelected: (value) {
              if (value == 'import') onImportCsv?.call();
              if (value == 'template') onDownloadCsvTemplate?.call();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(8),
                color: Colors.white,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.upload_file, size: 18),
                  SizedBox(width: 8),
                  Text('Import'),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(width: 12),
        ElevatedButton.icon(
          onPressed: onAddLead,
          icon: const Icon(Icons.add),
          label: const Text('Add Lead'),
        ),
      ],
    );
  }
}
