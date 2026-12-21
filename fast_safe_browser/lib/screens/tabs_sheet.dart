import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/premium_service.dart';
import 'browser_screen.dart';

class TabsSheet extends StatefulWidget {
  const TabsSheet({super.key, required this.browser});
  final BrowserScreenState browser;

  @override
  State<TabsSheet> createState() => _TabsSheetState();
}

class _TabsSheetState extends State<TabsSheet> {
  BrowserScreenState get b => widget.browser;

  /// Màn rộng: tab hiển thị dạng thẻ, 3 cột.
  Widget _grid(ScrollController scroll) => GridView.builder(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.6,
        ),
        itemCount: b.tabs.length,
        itemBuilder: (context, i) {
          final t = b.tabs[i];
          final scheme = Theme.of(context).colorScheme;
          final selected = i == b.current;
          return Material(
            color: t.incognito ? const Color(0xFF2B2E45) : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                b.switchTab(i);
                Navigator.pop(context);
              },
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: selected ? scheme.primary : Colors.transparent, width: 2.5),
                ),
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(t.incognito ? Icons.privacy_tip : (t.home ? Icons.home_outlined : Icons.public),
                        size: 18, color: t.incognito ? Colors.white70 : scheme.primary),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.close, color: t.incognito ? Colors.white70 : null),
                      onPressed: () => setState(() => b.closeTab(i)),
                    ),
                  ]),
                  const Spacer(),
                  Text(t.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: t.incognito ? Colors.white : null)),
                  if (!t.home && t.url.isNotEmpty)
                    Text(Uri.tryParse(t.url)?.host ?? t.url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            color: t.incognito ? Colors.white60 : scheme.onSurfaceVariant)),
                ]),
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final premium = context.watch<PremiumService>().isPremium;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
            child: Row(
              children: [
                Text(
                  premium ? 'Tabs (${b.tabs.length})' : 'Tabs (${b.tabs.length}/$kFreeTabLimit)',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Spacer(),
                if (b.tabs.any((t) => t.incognito))
                  TextButton(
                    onPressed: () => setState(b.closeIncognitoTabs),
                    child: const Text('Close private'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: MediaQuery.sizeOf(context).width >= 700
                ? _grid(scroll)
                : ListView.builder(
              controller: scroll,
              itemCount: b.tabs.length,
              itemBuilder: (context, i) {
                final t = b.tabs[i];
                final selected = i == b.current;
                return ListTile(
                  selected: selected,
                  leading: Icon(t.incognito ? Icons.privacy_tip : Icons.public),
                  title: Text(t.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: t.home || t.url.isEmpty
                      ? null
                      : Text(t.url, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => b.closeTab(i)),
                  ),
                  onTap: () {
                    b.switchTab(i);
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('New tab'),
                      onPressed: () {
                        Navigator.pop(context);
                        b.openTab(null);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.privacy_tip_outlined),
                      label: Text(premium ? 'Private tab' : 'Private tab (PRO)'),
                      onPressed: () {
                        Navigator.pop(context);
                        b.openTab(null, incognito: true);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
