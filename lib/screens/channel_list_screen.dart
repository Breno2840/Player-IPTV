import 'package:flutter/material.dart';
import '../models/channel.dart';
import '../services/api_service.dart';
import '../services/settings_service.dart';
import 'player_screen.dart';
import 'setup_screen.dart';

class ChannelListScreen extends StatefulWidget {
  const ChannelListScreen({super.key});
  @override
  State<ChannelListScreen> createState() => _ChannelListScreenState();
}
class _ChannelListScreenState extends State<ChannelListScreen> {
  late Future<List<Channel>> _future;
  @override
  void initState() { super.initState(); _future = _load(); }

  Future<List<Channel>> _load() async {
    final url = await SettingsService.readBaseUrl();
    if (url == null || url.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SetupScreen()));
      });
      return [];
    }
    return ApiService.fetchChannels(url);
  }
  Future<void> _refresh() async {
    setState(() => _future = _load());
    try { await _future; } catch (_) {}
  }
  Future<void> _changeSource() async {
    await SettingsService.clearBaseUrl();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SetupScreen()));
  }
  void _open(Channel channel) {
    if (channel.servers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Este canal não possui um player disponível.')));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerScreen(channel: channel, server: channel.servers.first)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Canais', style: TextStyle(fontWeight: FontWeight.w800)),
      Text('Sua programação', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.white54)),
    ]), actions: [IconButton(tooltip: 'Trocar API', onPressed: _changeSource, icon: const Icon(Icons.settings_outlined)), const SizedBox(width: 6)]),
    body: FutureBuilder<List<Channel>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return _MessageState(icon: Icons.cloud_off_outlined, title: 'Não foi possível carregar', message: snapshot.error.toString(), action: FilledButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const Text('Tentar novamente')));
        final channels = snapshot.data ?? [];
        if (channels.isEmpty) return _MessageState(icon: Icons.live_tv_outlined, title: 'Nenhum canal encontrado', message: 'A API não retornou canais. Atualize a lista ou configure outra fonte.', action: OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const Text('Atualizar')));
        return RefreshIndicator(onRefresh: _refresh, child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: channels.length, separatorBuilder: (_, __) => const SizedBox(height: 9),
          itemBuilder: (context, index) {
            final c = channels[index];
            final subtitle = c.currentProgram?.title.isNotEmpty == true ? c.currentProgram!.title : c.category;
            return Card(child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              leading: _Logo(url: c.logoUrl),
              title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(subtitle.isEmpty ? 'Canal de TV' : subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Icon(Icons.play_circle_fill_rounded, size: 30, color: Theme.of(context).colorScheme.primary),
              onTap: () => _open(c),
            ));
          },
        ));
      },
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo({required this.url});
  final String url;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Container(width: 52, height: 52, color: const Color(0xFF292938), alignment: Alignment.center,
      child: url.isEmpty ? const Icon(Icons.tv_rounded, color: Colors.white54) : Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.tv_rounded, color: Colors.white54))),
  );
}
class _MessageState extends StatelessWidget {
  const _MessageState({required this.icon, required this.title, required this.message, this.action});
  final IconData icon;
  final String title, message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 54, color: Colors.white38), const SizedBox(height: 18),
    Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
    const SizedBox(height: 8), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
    if (action != null) ...[const SizedBox(height: 20), action!],
  ])));
}
