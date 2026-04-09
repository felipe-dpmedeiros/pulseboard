import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onFinish,
  });

  final Future<void> Function() onFinish;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _index = 0;
  bool _finishing = false;

  static const _items = <_OnboardingItem>[
    _OnboardingItem(
      title: 'Bem-vindo ao PulseBoard',
      message:
          'Organize gastos, receitas e tarefas em um so lugar, com linguagem simples para o dia a dia.',
      icon: Icons.waving_hand_outlined,
    ),
    _OnboardingItem(
      title: 'Resumo financeiro facil',
      message:
          'Veja seu saldo, gastos e categorias com explicacoes claras. Toque em "Processar resumo" para uma leitura rapida do seu momento financeiro.',
      icon: Icons.auto_graph_outlined,
    ),
    _OnboardingItem(
      title: 'IA local com controle total',
      message:
          'Escolha se deseja ativar IA agora. Se quiser, voce pode baixar o modelo ja nesta introducao.',
      icon: Icons.smart_toy_outlined,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final aiEnabled = settingsProvider.settings.aiFeaturesEnabled;
    final isLast = _index == _items.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _finishing ? null : _finish,
                  child: const Text('Pular'),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _items.length,
                  onPageChanged: (value) {
                    setState(() => _index = value);
                  },
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Icon(
                                item.icon,
                                size: 44,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 26),
                            Text(
                              item.title,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              item.message,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (isLast) ...[
                const SizedBox(height: 10),
                _OnboardingAiSetupCard(
                  settingsProvider: settingsProvider,
                  aiEnabled: aiEnabled,
                ),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_items.length, (dotIndex) {
                  final active = dotIndex == _index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: active
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context)
                              .colorScheme
                              .outlineVariant
                              .withValues(alpha: 0.8),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _finishing
                      ? null
                      : () async {
                          if (isLast) {
                            await _finish();
                            return;
                          }

                          await _pageController.nextPage(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                          );
                        },
                  icon: _finishing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(isLast
                          ? Icons.check_circle_outline
                          : Icons.arrow_forward),
                  label: Text(isLast ? 'Comecar' : 'Continuar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _finish() async {
    setState(() => _finishing = true);
    try {
      await widget.onFinish();
    } finally {
      if (mounted) {
        setState(() => _finishing = false);
      }
    }
  }
}

class _OnboardingItem {
  const _OnboardingItem({
    required this.title,
    required this.message,
    required this.icon,
  });

  final String title;
  final String message;
  final IconData icon;
}

class _OnboardingAiSetupCard extends StatelessWidget {
  const _OnboardingAiSetupCard({
    required this.settingsProvider,
    required this.aiEnabled,
  });

  final SettingsProvider settingsProvider;
  final bool aiEnabled;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Deseja ativar as funcoes de IA?',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: true,
                  icon: Icon(Icons.smart_toy_outlined),
                  label: Text('Sim, ativar IA'),
                ),
                ButtonSegment<bool>(
                  value: false,
                  icon: Icon(Icons.block_outlined),
                  label: Text('Nao por enquanto'),
                ),
              ],
              selected: {aiEnabled},
              onSelectionChanged: (selection) {
                settingsProvider.setAiFeaturesEnabled(selection.first);
              },
            ),
            if (aiEnabled) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: settingsProvider.aiModelDownloading
                      ? null
                      : () => _startDownload(context),
                  icon: settingsProvider.aiModelDownloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_outlined),
                  label: const Text('Baixar modelo agora'),
                ),
              ),
              if (settingsProvider.aiModelDownloadHasActiveSession) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: settingsProvider.aiModelDownloadProgress > 0
                      ? settingsProvider.aiModelDownloadProgress
                      : null,
                ),
                const SizedBox(height: 4),
                Text(
                  '${settingsProvider.aiModelDownloadPercent}% concluido',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  'Status: ${settingsProvider.aiModelDownloadStatusLabel}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  settingsProvider.aiModelDownloadTransferredLabel,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'Velocidade: ${settingsProvider.aiModelDownloadSpeedLabel}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'ETA: ${settingsProvider.aiModelDownloadEtaLabel}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (settingsProvider.aiModelDownloadStalled) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Sem progresso recente. Tente pausar e retomar.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (settingsProvider.supportsBackgroundModelDownload) ...[
                  const SizedBox(height: 6),
                  Text(
                    'No Android, o download continua em background com notificacao.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (settingsProvider.aiModelCanPause)
                        OutlinedButton.icon(
                          onPressed: () =>
                              settingsProvider.pauseAiModelDownload(),
                          icon: const Icon(Icons.pause_circle_outline),
                          label: const Text('Pausar'),
                        ),
                      if (settingsProvider.aiModelCanResume)
                        OutlinedButton.icon(
                          onPressed: () =>
                              settingsProvider.resumeAiModelDownload(),
                          icon: const Icon(Icons.play_circle_outline),
                          label: const Text('Retomar'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            settingsProvider.cancelAiModelDownload(),
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('Cancelar'),
                      ),
                    ],
                  ),
                ],
              ],
              if (settingsProvider.aiModelCanRetry &&
                  !settingsProvider.aiModelDownloadHasActiveSession) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => settingsProvider.retryAiModelDownload(),
                  icon: const Icon(Icons.refresh_outlined),
                  label: const Text('Tentar novamente'),
                ),
              ],
              if (settingsProvider.aiModelDownloadError != null) ...[
                const SizedBox(height: 8),
                Text(
                  settingsProvider.aiModelDownloadError!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _startDownload(BuildContext context) async {
    final success = await settingsProvider.downloadAiModelFromHuggingFace();
    final message = success
        ? (settingsProvider.supportsBackgroundModelDownload
            ? 'Download iniciado em background.'
            : 'Modelo baixado com sucesso.')
        : (settingsProvider.aiModelDownloadError ??
            'Falha ao iniciar download.');

    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
