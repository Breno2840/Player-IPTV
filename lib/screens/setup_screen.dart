import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/settings_service.dart';
import 'channel_list_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _url = TextEditingController();
  bool _testing = false, _saving = false, _ok = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    SettingsService.readBaseUrl().then((v) { if (mounted && v != null) _url.text = v; });
  }
  @override
  void dispose() { _url.dispose(); super.dispose(); }

  Future<void> _test() async {
    FocusScope.of(context).unfocus();
    setState(() { _testing = true; _message = null; });
    try {
      final count = await ApiService.testConnection(_url.text);
      if (mounted) setState(() { _ok = true; _message = 'Conexão realizada! $count canal(is) encontrado(s).'; });
    } catch (e) {
      if (mounted) setState(() { _ok = false; _message = e.toString(); });
    } finally { if (mounted) setState(() => _testing = false); }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_url.text.trim().isEmpty) {
      setState(() { _ok = false; _message = 'Informe a URL base da API para continuar.'; });
      return;
    }
    setState(() => _saving = true);
    try {
      await SettingsService.saveBaseUrl(_url.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const ChannelListScreen()));
    } catch (_) {
      if (mounted) setState(() { _ok = false; _message = 'Não foi possível salvar a configuração.'; });
    } finally { if (mounted) setState(() => _saving = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Padding(padding: const EdgeInsets.all(24), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          Container(width: 58, height: 58, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(18)), child: Icon(Icons.live_tv_rounded, size: 30, color: Theme.of(context).colorScheme.onPrimaryContainer)),
          const SizedBox(height: 28),
          Text('Vamos configurar\nseu player', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.12)),
          const SizedBox(height: 10),
          Text('Adicione a fonte de canais que você deseja utilizar.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.white70)),
          const SizedBox(height: 32),
          Text('URL BASE DA API', style: Theme.of(context).textTheme.labelMedium?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(controller: _url, keyboardType: TextInputType.url, autocorrect: false, decoration: const InputDecoration(hintText: 'https://seu-servidor.com', prefixIcon: Icon(Icons.link_rounded))),
          const SizedBox(height: 10),
          Text('O caminho /channels será acrescentado automaticamente.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white60)),
          if (_message != null) ...[
            const SizedBox(height: 16),
            Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: (_ok ? Colors.green : Colors.red).withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [Icon(_ok ? Icons.check_circle_outline : Icons.error_outline, color: _ok ? Colors.greenAccent : Colors.redAccent), const SizedBox(width: 10), Expanded(child: Text(_message!, style: TextStyle(color: _ok ? Colors.greenAccent : Colors.redAccent)))])),
          ],
          const SizedBox(height: 22),
          SizedBox(width: double.infinity, height: 52, child: OutlinedButton.icon(onPressed: _testing || _saving ? null : _test, icon: _testing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.wifi_tethering_rounded), label: Text(_testing ? 'Testando conexão...' : 'Testar conexão'))),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, height: 54, child: FilledButton(onPressed: _testing || _saving ? null : _save, child: _saving ? const CircularProgressIndicator() : const Text('Salvar e continuar'))),
          const Spacer(),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline_rounded, size: 17, color: Colors.white54), const SizedBox(width: 9),
            Expanded(child: Text('Este aplicativo é apenas um reprodutor. Você é responsável pela origem e pelos direitos de uso do conteúdo configurado.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white54, height: 1.4))),
          ]),
        ],
      )),
    ))),
  );
}
