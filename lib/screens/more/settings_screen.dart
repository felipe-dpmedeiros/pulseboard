import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/ai_model_catalog.dart';
import '../../models/app_settings.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/task_provider.dart';
import 'widgets/color_seed_picker.dart';
import 'widgets/theme_mode_selector.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    this.embedded = false,
  });

  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final content = _SettingsContent(embedded: embedded);

    if (embedded) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Configuracoes')),
      body: content,
    );
  }
}

class _SettingsContent extends StatelessWidget {
  const _SettingsContent({required this.embedded});

  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final settings = settingsProvider.settings;
    final selectedModel = settingsProvider.selectedAiModel;

    final settingsChildren = <Widget>[
      Text('Seguranca', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 10),
      Card(
        child: Column(
          children: [
            SwitchListTile.adaptive(
              title: const Text('Senha para entrar no aplicativo'),
              subtitle: const Text('Protege o acesso com PIN numerico.'),
              value: settings.appLockEnabled,
              onChanged: (enabled) => _toggleAppLock(context, enabled),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.pin_outlined),
              title: Text(
                settings.appPinHash.isEmpty ? 'Definir senha' : 'Alterar senha',
              ),
              subtitle: const Text('Use ao menos 4 digitos.'),
              onTap: () => _openSetPinDialog(context),
            ),
            if (settings.appPinHash.isNotEmpty) ...[
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.lock_reset_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('Remover senha de entrada'),
                onTap: () => _confirmRemovePin(context),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 20),
      Text('Inteligencia Artificial',
          style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ativar funcoes de IA'),
                subtitle: const Text(
                  'Libera assistente financeiro e processamento inteligente.',
                ),
                value: settings.aiFeaturesEnabled,
                onChanged: settingsProvider.setAiFeaturesEnabled,
              ),
              const SizedBox(height: 10),
              if (settingsProvider.aiModelCatalogLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(),
                )
              else if (settingsProvider.aiModelCatalog.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  ),
                  child: Text(
                    settingsProvider.aiModelCatalogError ??
                        'Catalogo de modelos indisponivel no momento.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else
                _AiModelCatalogPanel(
                  models: settingsProvider.aiModelCatalog,
                  selectedModelId: selectedModel?.modelId,
                  onModelSelected: (modelId) => context
                      .read<SettingsProvider>()
                      .setSelectedAiModel(modelId, updateDownloadUrl: false),
                  onApplyDownloadUrl: () => context
                      .read<SettingsProvider>()
                      .applySelectedModelDownloadUrl(),
                ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.link_outlined),
                title: const Text('URL do modelo (Hugging Face)'),
                subtitle: Text(
                  settings.aiModelDownloadUrl,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editAiModelUrl(context),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: settingsProvider.aiModelDownloading
                      ? null
                      : () => _downloadAiModel(context),
                  icon: settingsProvider.aiModelDownloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_outlined),
                  label: Text(
                    selectedModel == null
                        ? 'Baixar modelo via Hugging Face'
                        : 'Baixar ${selectedModel.name}',
                  ),
                ),
              ),
              if (settingsProvider.supportsBackgroundModelDownload) ...[
                const SizedBox(height: 8),
                Text(
                  'No Android, o download segue em background com notificacao.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              if (settingsProvider.aiModelDownloadHasActiveSession) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: settingsProvider.aiModelDownloadProgress > 0
                      ? settingsProvider.aiModelDownloadProgress
                      : null,
                ),
                const SizedBox(height: 6),
                Text(
                  '${settingsProvider.aiModelDownloadPercent}% concluido',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 4),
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
                    'Sem progresso recente. Verifique rede/energia e tente retomar.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (settingsProvider.supportsBackgroundModelDownload) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (settingsProvider.aiModelCanPause)
                        OutlinedButton.icon(
                          onPressed: () => context
                              .read<SettingsProvider>()
                              .pauseAiModelDownload(),
                          icon: const Icon(Icons.pause_circle_outline),
                          label: const Text('Pausar'),
                        ),
                      if (settingsProvider.aiModelCanResume)
                        OutlinedButton.icon(
                          onPressed: () => context
                              .read<SettingsProvider>()
                              .resumeAiModelDownload(),
                          icon: const Icon(Icons.play_circle_outline),
                          label: const Text('Retomar'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => context
                            .read<SettingsProvider>()
                            .cancelAiModelDownload(),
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        context.read<SettingsProvider>().retryAiModelDownload(),
                    icon: const Icon(Icons.refresh_outlined),
                    label: const Text('Tentar novamente'),
                  ),
                ),
              ],
              if (settingsProvider.aiModelDownloadError != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    settingsProvider.aiModelDownloadError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                settings.aiModelPath.trim().isEmpty
                    ? 'Modelo atual: nenhum arquivo baixado/selecionado.'
                    : 'Modelo atual: ${settings.aiModelPath}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      Text('Aparencia', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Personalizacao de tema',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              ThemeModeSelector(
                value: settings.themeMode,
                onChanged: settingsProvider.setThemeMode,
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Usar cores do dispositivo (Dynamic Color)'),
                subtitle:
                    const Text('Desative para usar a paleta manual abaixo.'),
                value: settings.useDynamicColor,
                onChanged: settingsProvider.toggleDynamicColor,
              ),
              const SizedBox(height: 8),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 220),
                opacity: settings.useDynamicColor ? 0.45 : 1,
                child: IgnorePointer(
                  ignoring: settings.useDynamicColor,
                  child: ColorSeedPicker(
                    options: SettingsProvider.seedOptions,
                    selected: settings.seedColor,
                    onSelected: settingsProvider.setSeedColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      _ThemePreviewCard(
        seedColor: settings.seedColor,
        useDynamicColor: settings.useDynamicColor,
      ),
      const SizedBox(height: 22),
      Text('Financas', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Moeda padrao'),
        trailing: DropdownButton<String>(
          value: settings.currencyCode,
          items: const [
            DropdownMenuItem(value: 'BRL', child: Text('R\$ BRL')),
            DropdownMenuItem(value: 'USD', child: Text('\$ USD')),
            DropdownMenuItem(value: 'EUR', child: Text('EUR')),
          ],
          onChanged: (value) {
            if (value != null) {
              settingsProvider.setCurrency(value);
            }
          },
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Dia de fechamento: ${settings.closingDay}'),
        subtitle: Slider(
          value: settings.closingDay.toDouble(),
          min: 1,
          max: 31,
          divisions: 30,
          label: settings.closingDay.toString(),
          onChanged: (value) => settingsProvider.setClosingDay(value.round()),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Dia padrao do salario: ${settings.salaryDay}'),
        subtitle: Slider(
          value: settings.salaryDay.toDouble(),
          min: 1,
          max: 31,
          divisions: 30,
          label: settings.salaryDay.toString(),
          onChanged: (value) => settingsProvider.setSalaryDay(value.round()),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Dia padrao dos gastos: ${settings.expenseDay}'),
        subtitle: Slider(
          value: settings.expenseDay.toDouble(),
          min: 1,
          max: 31,
          divisions: 30,
          label: settings.expenseDay.toString(),
          onChanged: (value) => settingsProvider.setExpenseDay(value.round()),
        ),
      ),
      const SizedBox(height: 12),
      Text('Notificacoes', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const Text('Lembretes de tarefas'),
        value: settings.taskReminders,
        onChanged: settingsProvider.toggleTaskReminders,
      ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const Text('Alertas de orcamento'),
        value: settings.budgetAlerts,
        onChanged: settingsProvider.toggleBudgetAlerts,
      ),
      const SizedBox(height: 12),
      Text('Dados', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.file_upload_outlined),
        title: const Text('Exportar tarefas'),
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Exportacao iniciada em breve.')),
          );
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          Icons.delete_sweep_outlined,
          color: Theme.of(context).colorScheme.error,
        ),
        title: const Text('Limpar todas as tarefas'),
        onTap: () => _confirmClearTasks(context),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          Icons.delete_forever_outlined,
          color: Theme.of(context).colorScheme.error,
        ),
        title: const Text('Limpar transacoes'),
        onTap: () => _confirmClearTransactions(context),
      ),
      const SizedBox(height: 12),
      Text('Sobre', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.info_outline),
        title: Text('Versao'),
        subtitle: Text('1.0.0'),
      ),
      const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.flutter_dash),
        title: Text('Feito com Flutter + Material 3'),
      ),
    ];

    if (embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: settingsChildren,
      );
    }

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: settingsChildren,
    );

    return SafeArea(child: body);
  }

  Future<void> _toggleAppLock(BuildContext context, bool enabled) async {
    final settingsProvider = context.read<SettingsProvider>();

    if (enabled && settingsProvider.settings.appPinHash.isEmpty) {
      await _openSetPinDialog(context);
      return;
    }

    final success = await settingsProvider.setAppLockEnabled(enabled);
    if (!success && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Defina uma senha para ativar o bloqueio.'),
        ),
      );
    }
  }

  Future<void> _openSetPinDialog(BuildContext context) async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Definir senha de entrada'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 8,
                decoration: const InputDecoration(
                  labelText: 'Senha (minimo 4 digitos)',
                  counterText: '',
                ),
              ),
              TextField(
                controller: confirmController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 8,
                decoration: const InputDecoration(
                  labelText: 'Confirmar senha',
                  counterText: '',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final pin = pinController.text.trim();
                final confirm = confirmController.text.trim();

                if (pin.length < 4) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('A senha deve ter ao menos 4 digitos.'),
                    ),
                  );
                  return;
                }

                if (pin != confirm) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('As senhas informadas nao conferem.'),
                    ),
                  );
                  return;
                }

                await context.read<SettingsProvider>().setAppPin(pin);

                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Senha atualizada com sucesso.')),
                  );
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmRemovePin(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Remover senha?'),
          content: const Text(
            'O app deixara de pedir senha para entrada.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Remover'),
            ),
          ],
        );
      },
    );

    if (confirm == true && context.mounted) {
      await context.read<SettingsProvider>().clearAppPin();
    }
  }

  Future<void> _editAiModelUrl(BuildContext context) async {
    final settings = context.read<SettingsProvider>().settings;
    final controller = TextEditingController(text: settings.aiModelDownloadUrl);

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('URL do modelo (Hugging Face)'),
          content: TextField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: AppSettings.publicGemma3nUrl,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                controller.text = AppSettings.publicGemma3nUrl;
                controller.selection = TextSelection.collapsed(
                  offset: controller.text.length,
                );
              },
              child: const Text('Usar URL publica testada'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                await context
                    .read<SettingsProvider>()
                    .setAiModelDownloadUrl(controller.text);
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _downloadAiModel(BuildContext context) async {
    final provider = context.read<SettingsProvider>();
    await provider.applySelectedModelDownloadUrl();
    final success = await provider.downloadAiModelFromHuggingFace();
    final errorMessage = provider.aiModelDownloadError?.trim();

    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? (provider.supportsBackgroundModelDownload
                  ? 'Download iniciado em background. Acompanhe pela notificacao e pela barra de progresso.'
                  : 'Download finalizado. Modelo pronto para uso local.')
              : (errorMessage?.isNotEmpty == true
                  ? errorMessage!
                  : 'Falha ao baixar modelo. Revise a URL e tente novamente.'),
        ),
      ),
    );
  }

  Future<void> _confirmClearTasks(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Limpar tarefas?'),
          content: const Text('Isso removera todas as tarefas salvas.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Limpar'),
            ),
          ],
        );
      },
    );

    if (confirm == true && context.mounted) {
      await context.read<TaskProvider>().clearAll();
    }
  }

  Future<void> _confirmClearTransactions(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Limpar transacoes?'),
          content: const Text('Isso removera todo o historico financeiro.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Limpar'),
            ),
          ],
        );
      },
    );

    if (confirm == true && context.mounted) {
      await context.read<FinanceProvider>().clearAllTransactions();
    }
  }
}

class _AiModelCatalogPanel extends StatelessWidget {
  const _AiModelCatalogPanel({
    required this.models,
    required this.selectedModelId,
    required this.onModelSelected,
    required this.onApplyDownloadUrl,
  });

  final List<AiModelCatalogItem> models;
  final String? selectedModelId;
  final ValueChanged<String> onModelSelected;
  final VoidCallback onApplyDownloadUrl;

  @override
  Widget build(BuildContext context) {
    AiModelCatalogItem? selected;
    if (selectedModelId != null) {
      for (final item in models) {
        if (item.modelId == selectedModelId) {
          selected = item;
          break;
        }
      }
    }

    selected ??= models.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          value: selected.modelId,
          decoration: const InputDecoration(
            labelText: 'Modelo oficial (allowlist)',
          ),
          items: models
              .map(
                (model) => DropdownMenuItem<String>(
                  value: model.modelId,
                  child: Text(model.name),
                ),
              )
              .toList(growable: false),
          onChanged: (value) {
            if (value != null) {
              onModelSelected(value);
            }
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _CapabilityChip(
              icon: Icons.photo_outlined,
              label: selected.supportsImage ? 'Imagem' : 'Sem imagem',
              active: selected.supportsImage,
            ),
            _CapabilityChip(
              icon: Icons.mic_none,
              label: selected.supportsAudio ? 'Audio' : 'Sem audio',
              active: selected.supportsAudio,
            ),
            _CapabilityChip(
              icon: Icons.psychology_outlined,
              label: selected.supportsThinking ? 'Thinking' : 'Padrao',
              active: selected.supportsThinking,
            ),
            _CapabilityChip(
              icon: Icons.memory_outlined,
              label: 'RAM >= ${selected.minDeviceMemoryInGb} GB',
              active: true,
            ),
            _CapabilityChip(
              icon: Icons.storage_outlined,
              label: selected.sizeLabel(),
              active: true,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          selected.description,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Text(
          'URL sugerida: ${selected.buildDownloadUrl()}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onApplyDownloadUrl,
            icon: const Icon(Icons.link),
            label: const Text('Aplicar URL do modelo selecionado'),
          ),
        ),
        const SizedBox(height: 6),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            'Listagem completa de modelos (${models.length})',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          children: models
              .map(
                (model) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _AiModelSummaryCard(model: model),
                ),
              )
              .toList(growable: false),
        ),
      ],
    );
  }
}

class _AiModelSummaryCard extends StatelessWidget {
  const _AiModelSummaryCard({required this.model});

  final AiModelCatalogItem model;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            model.name,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            '${model.sizeLabel()} - RAM >= ${model.minDeviceMemoryInGb} GB',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            model.taskTypes.map(_taskTypeLabel).join(' | '),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _CapabilityChip extends StatelessWidget {
  const _CapabilityChip({
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outline;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: color),
          ),
        ],
      ),
    );
  }
}

String _taskTypeLabel(AiModelTaskType taskType) {
  return switch (taskType) {
    AiModelTaskType.llmChat => 'chat',
    AiModelTaskType.llmPromptLab => 'prompt_lab',
    AiModelTaskType.llmAgentChat => 'agent_chat',
    AiModelTaskType.llmAskImage => 'ask_image',
    AiModelTaskType.llmAskAudio => 'ask_audio',
    AiModelTaskType.llmTinyGarden => 'tiny_garden',
    AiModelTaskType.llmMobileActions => 'mobile_actions',
  };
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.seedColor,
    required this.useDynamicColor,
  });

  final Color seedColor;
  final bool useDynamicColor;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: seedColor);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Preview do tema',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(
                useDynamicColor
                    ? 'Cor atual: Sistema (dinamica)'
                    : 'Cor atual: Paleta manual',
                key: ValueKey(useDynamicColor),
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _ColorSwatchTile(color: scheme.primary, label: 'Primary'),
                const SizedBox(width: 8),
                _ColorSwatchTile(color: scheme.secondary, label: 'Secondary'),
                const SizedBox(width: 8),
                _ColorSwatchTile(color: scheme.surface, label: 'Surface'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorSwatchTile extends StatelessWidget {
  const _ColorSwatchTile({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Container(
            height: 36,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}
