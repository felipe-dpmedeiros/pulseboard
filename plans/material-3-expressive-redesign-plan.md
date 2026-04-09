# Plano de Redesign Material 3 Expressivo - PulseBoard

## Visão Geral

Transformar o PulseBoard em um aplicativo com design Material 3 Expressivo, utilizando cores dinâmicas do sistema, navegação por aba inferior e uma aba de configurações para personalização de tema e paleta de cores.

## Arquitetura do Projeto

```mermaid
graph TB
    subgraph "Camada de Apresentação"
        A[Main App]
        B[Bottom Navigation]
        C[Dashboard Screen]
        D[Tasks Screen]
        E[Settings Screen]
        F[Create Task Screen]
    end
    
    subgraph "Camada de Tema"
        G[Theme Manager]
        H[Color Scheme Provider]
        I[Dynamic Color Service]
    end
    
    subgraph "Camada de Estado"
        J[Task Provider]
        K[Theme Provider]
    end
    
    A --> B
    B --> C
    B --> D
    B --> E
    B --> F
    G --> H
    H --> I
    J --> C
    J --> D
    J --> F
    K --> G
```

## Estrutura de Navegação

```mermaid
graph LR
    A[Dashboard] --> B[Tasks]
    A --> C[Settings]
    B --> D[Create Task]
    B --> E[Task Details]
    C --> F[Theme Settings]
    C --> G[Color Palette Settings]
```

## Componentes Principais

### 1. Sistema de Tema Material 3 Expressivo

- **Dynamic Color**: Implementação de cores dinâmicas baseadas no wallpaper do dispositivo
- **Tema Claro/Escuro**: Suporte completo para ambos os modos
- **Paletas Personalizáveis**: 8+ paletas de cores Material 3 Expressivo
- **Persistência**: Salvamento das preferências do usuário

### 2. Navegação por BottomNavigationBar

- **Dashboard**: Visão geral com estatísticas
- **Tasks**: Lista completa de tarefas
- **Settings**: Configurações do app

### 3. Tela de Configurações

- **Modo de Tema**: Claro, Escuro, Automático
- **Paleta de Cores**: Seleção entre 8+ paletas Material 3
- **Sobre**: Informações do app

## Lista de Tarefas

### Fase 1: Preparação e Dependências

- [ ] Adicionar dependências necessárias (material_color_utilities, shared_preferences)
- [ ] Configurar estrutura de pastas para tema e navegação
- [ ] Criar enums para paletas de cores e modos de tema

### Fase 2: Sistema de Tema Material 3

- [ ] Criar serviço de cores dinâmicas (DynamicColorService)
- [ ] Implementar ThemeProvider com estado reativo
- [ ] Criar ThemeManager para gerenciamento de temas
- [ ] Implementar 8+ paletas de cores Material 3 Expressivo
- [ ] Criar tema claro e escuro para cada paleta
- [ ] Implementar persistência de preferências (shared_preferences)

### Fase 3: Navegação por Bottom Navigation

- [ ] Criar widget BottomNavigationBar personalizado
- [ ] Refatorar MainApp para usar BottomNavigation
- [ ] Criar estrutura de screens container
- [ ] Implementar transições suaves entre abas
- [ ] Adicionar indicadores de atividade nas abas

### Fase 4: Tela de Configurações

- [ ] Criar SettingsScreen com Material 3 design
- [ ] Implementar ThemeModeSelector (Claro/Escuro/Automático)
- [ ] Implementar ColorPaletteSelector (8+ opções)
- [ ] Adicionar preview em tempo real das paletas
- [ ] Criar seção "Sobre" do app
- [ ] Implementar feedback visual das mudanças

### Fase 5: Atualização das Telas Existentes

- [ ] Atualizar DashboardScreen com Material 3 components
- [ ] Atualizar TasksScreen com Material 3 design
- [ ] Atualizar CreateTaskScreen com Material 3 inputs
- [ ] Refatorar TaskTile com Material 3 styling
- [ ] Atualizar CustomCard para usar Material 3 Elevation
- [ ] Atualizar EmptyStateWidget com Material 3 icons

### Fase 6: Polimento e Animações

- [ ] Adicionar animações Material 3 (shared axis, fade)
- [ ] Implementar ripple effects em todos os interactive elements
- [ ] Ajustar tipografia para hierarquia Material 3
- [ ] Otimizar spacing e padding (8dp grid)
- [ ] Testar em diferentes tamanhos de tela
- [ ] Verificar contraste de cores (WCAG AA)

### Fase 7: Testes e Validação

- [ ] Testar em dispositivo Android com dynamic color
- [ ] Testar em dispositivo Android sem dynamic color
- [ ] Verificar transição entre temas claros/escuros
- [ ] Testar todas as 8+ paletas de cores
- [ ] Validar navegação entre abas
- [ ] Testar persistência de preferências

## Especificações Técnicas

### Dependências Adicionais

```yaml
dependencies:
  material_color_utilities: ^0.5.0  # Para cores dinâmicas
  shared_preferences: ^2.2.2        # Para persistência
```

### Estrutura de Pastas

```
lib/
├── core/
│   ├── constants/
│   │   └── app_constants.dart
│   ├── theme/
│   │   ├── app_theme.dart
│   │   ├── theme_provider.dart
│   │   ├── theme_manager.dart
│   │   └── dynamic_color_service.dart
│   └── services/
│       └── storage_service.dart
├── presentation/
│   ├── providers/
│   │   ├── task_provider.dart
│   │   └── theme_provider.dart
│   ├── screens/
│   │   ├── dashboard_screen.dart
│   │   ├── tasks_screen.dart
│   │   ├── settings_screen.dart
│   │   ├── create_task_screen.dart
│   │   └── components/
│   │       ├── bottom_navigation.dart
│   │       └── theme_selector.dart
│   └── widgets/
│       ├── task_tile.dart
│       ├── custom_card.dart
│       ├── empty_state_widget.dart
│       └── stat_widget.dart
└── main.dart
```

### Paletas de Cores Material 3 Expressivo

1. **Primary Blue** - Azul padrão Material
2. **Primary Purple** - Roxo vibrante
3. **Primary Pink** - Rosa moderno
4. **Primary Teal** - Verde-azulado
5. **Primary Orange** - Laranja energético
6. **Primary Red** - Vermelho ousado
7. **Primary Green** - Verde natural
8. **Primary Gray** - Cinza neutro

### Componentes Material 3 a Implementar

- **BottomNavigationBar** com seleção por indicador
- **Scaffold** com appBar flutuante
- **FilledButton** com elevation 0
- **OutlinedButton** com border radius 20
- **TextButton** com padding reduzido
- **TextField** com outline border
- **Checkbox** com shape circular
- **Switch** com track color dinâmico
- **Chip** com label e avatar
- **Dialog** com elevation 6
- **SnackBar** com action button
- **FloatingActionButton** com shape circular

## Diagrama de Fluxo de Tema

```mermaid
flowchart TD
    A[App Inicia] --> B{Dynamic Color Disponível?}
    B -->|Sim| C[Gerar Cor do Wallpaper]
    B -->|Não| D[Usar Cor Padrão]
    C --> E[Carregar Preferências]
    D --> E
    E --> F{Preferência Salva?}
    F -->|Sim| G[Aplicar Tema Salvo]
    F -->|Não| H[Aplicar Tema Padrão]
    G --> I[Renderizar UI]
    H --> I
    I --> J{Usuário Altera Tema?}
    J -->|Sim| K[Atualizar ThemeProvider]
    J -->|Não| L[Manter Tema Atual]
    K --> M[Salvar Preferência]
    M --> I
    L --> I
```

## Considerações de Design

### Espaçamento (8dp Grid)

- **Small**: 8dp
- **Medium**: 16dp
- **Large**: 24dp
- **Extra Large**: 32dp

### Border Radius

- **Small**: 4dp (checkbox, radio)
- **Medium**: 8dp (buttons, inputs)
- **Large**: 12dp (cards, dialogs)
- **Extra Large**: 16dp (fab, chips)
- **Pill**: 20dp (chips, bottom nav)

### Tipografia Material 3

- **Display Large**: 40px, 600
- **Display Medium**: 36px, 600
- **Display Small**: 32px, 600
- **Headline Large**: 28px, 600
- **Headline Medium**: 24px, 600
- **Headline Small**: 22px, 600
- **Title Large**: 22px, 500
- **Title Medium**: 16px, 500
- **Title Small**: 14px, 500
- **Body Large**: 16px, 400
- **Body Medium**: 14px, 400
- **Body Small**: 12px, 400
- **Label Large**: 14px, 500
- **Label Medium**: 12px, 500
- **Label Small**: 11px, 500

### Elevation

- **Level 0**: 0dp (surface)
- **Level 1**: 1dp (cards)
- **Level 2**: 3dp (fab, dialogs)
- **Level 3**: 6dp (menus)

## Cronograma Estimado

| Fase | Duração Estimada |
|------|------------------|
| Fase 1: Preparação | 1-2 horas |
| Fase 2: Sistema de Tema | 3-4 horas |
| Fase 3: Navegação | 2-3 horas |
| Fase 4: Settings Screen | 2-3 horas |
| Fase 5: Atualização de Telas | 4-5 horas |
| Fase 6: Polimento | 2-3 horas |
| Fase 7: Testes | 1-2 horas |
| **Total** | **15-22 horas** |

## Próximos Passos

1. **Aprovação do Plano**: Usuário revisa e aprova o plano
2. **Switch para Code Mode**: Mudar para modo de implementação
3. **Execução Fase por Fase**: Implementar cada fase sequencialmente
4. **Testes Contínuos**: Validar cada mudança durante a implementação
4. **Revisão Final**: Verificar todos os requisitos atendidos
