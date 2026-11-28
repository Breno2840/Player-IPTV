# Player IPTV

Player IPTV genérico desenvolvido em Flutter. O usuário configura a URL base da própria API; o aplicativo acrescenta `/channels`, valida a resposta e apresenta os canais recebidos.

## Contrato esperado

A API deve retornar JSON com `success: true` e `data` como lista. Cada canal pode incluir `id`, `name`, `description`, `logo`, `category`, `servers` e programação opcional. Servidores aceitam `provider`, `quality` e `embed_url`, além de aliases comuns.

## Executar

1. Instale Flutter e Android SDK.
2. Execute `flutter create --platforms=android .` para gerar os arquivos de plataforma.
3. Execute `flutter pub get`.
4. Execute `flutter run`.

O aplicativo não inclui fontes, listas ou conteúdo. A origem e os direitos de uso do conteúdo configurado são responsabilidade do usuário.
