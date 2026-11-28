import 'package:flutter_test/flutter_test.dart';
import 'package:player_iptv/models/channel.dart';

void main() {
  group('Channel.fromJson API schema', () {
    test('reads embeds and EPG fields from the supplied API format', () {
      final channel = Channel.fromJson({
        'id': 'canal-exemplo-1',
        'name': 'Canal Exemplo 1',
        'description': 'Canal fictício',
        'logo_url': 'https://cdn.example.test/logo.png',
        'category': 'Entretenimento',
        'embeds': [
          {
            'provider': 'Servidor Exemplo',
            'quality': 'HD',
            'embed_url': 'https://embed.example.test/canal1',
          },
        ],
        'epg': {
          'current': {
            'title': 'Programa Atual',
            'description': 'Descrição',
            'formatted_time': '18:25 às 19:00',
            'start_time': 1783545900,
            'end_time': 1783550100,
            'image': 'https://cdn.example.test/programa.jpg',
          },
          'next': null,
        },
      });

      expect(channel.servers, hasLength(1));
      expect(channel.servers.first.provider, 'Servidor Exemplo');
      expect(channel.servers.first.quality, 'HD');
      expect(channel.servers.first.embedUrl, 'https://embed.example.test/canal1');
      expect(channel.logoUrl, 'https://cdn.example.test/logo.png');
      expect(channel.currentProgram?.title, 'Programa Atual');
      expect(channel.currentProgram?.time, '18:25 às 19:00');
      expect(channel.currentProgram?.start, 1783545900);
      expect(channel.nextProgram, isNull);
    });

    test('supports an empty embeds list and null EPG', () {
      final channel = Channel.fromJson({
        'id': 'canal-exemplo-2',
        'name': 'Canal sem player',
        'embeds': [],
        'epg': null,
      });

      expect(channel.servers, isEmpty);
      expect(channel.currentProgram, isNull);
      expect(channel.nextProgram, isNull);
    });

    test('ignores embed entries without a usable URL', () {
      final channel = Channel.fromJson({
        'id': 'canal-exemplo-3',
        'embeds': [
          {'provider': 'Inválido', 'quality': 'HD'},
          {'provider': 'Válido', 'quality': 'SD', 'embed_url': 'https://embed.example.test/live'},
        ],
      });

      expect(channel.servers, hasLength(1));
      expect(channel.servers.single.provider, 'Válido');
    });
  });
}
