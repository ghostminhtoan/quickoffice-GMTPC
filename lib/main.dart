import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const OfficeForgeApp());
}

class OfficeSuiteOption {
  const OfficeSuiteOption({
    required this.id,
    required this.label,
    required this.productId,
    required this.defaultChannel,
    required this.licenseType,
  });

  final String id;
  final String label;
  final String productId;
  final String defaultChannel;
  final String licenseType;
}

const List<OfficeSuiteOption> kOfficeSuites = [
  OfficeSuiteOption(
    id: 'm365',
    label: 'Microsoft 365 Apps',
    productId: 'O365ProPlusRetail',
    defaultChannel: 'Current',
    licenseType: 'Subscription / Retail',
  ),
  OfficeSuiteOption(
    id: 'ltsc2024',
    label: 'Office LTSC 2024 (Perpetual)',
    productId: 'ProPlus2024Volume',
    defaultChannel: 'PerpetualVL2024',
    licenseType: 'LTSC 2024 Volume',
  ),
  OfficeSuiteOption(
    id: 'office2021',
    label: 'Office 2021 Professional Plus',
    productId: 'ProPlus2021Volume',
    defaultChannel: 'PerpetualVL2021',
    licenseType: '2021 Volume / MAK',
  ),
  OfficeSuiteOption(
    id: 'office2019',
    label: 'Office 2019 Professional Plus',
    productId: 'ProPlus2019Volume',
    defaultChannel: 'PerpetualVL2019',
    licenseType: '2019 Volume / MAK',
  ),
  OfficeSuiteOption(
    id: 'office2016',
    label: 'Office 2016 Professional Plus',
    productId: 'ProPlusRetail',
    defaultChannel: 'Current',
    licenseType: '2016 Volume / MAK',
  ),
];

const List<String> kAllApps = [
  'Word',
  'Excel',
  'PowerPoint',
  'Outlook',
  'Access',
  'Publisher',
  'OneNote',
  'Visio',
  'Project',
];

const List<String> kChannels = [
  'Current',
  'MonthlyEnterprise',
  'SemiAnnual',
  'PerpetualVL2024',
  'PerpetualVL2021',
  'PerpetualVL2019',
];

const List<String> kLanguages = [
  'en-us',
  'vi-vn',
  'ja-jp',
  'zh-cn',
];

bool validateProductKeyFormat(String raw) {
  final trimmed = raw.trim().toUpperCase();
  final groups = trimmed.split('-');
  if (groups.length != 5) return false;
  final re = RegExp(r'^[A-Z0-9]{5}$');
  return groups.every(re.hasMatch);
}

String maskProductKey(String raw) {
  final trimmed = raw.trim().toUpperCase();
  final groups = trimmed.split('-');
  if (groups.length == 5 && groups.last.length == 5) {
    return 'XXXXX-XXXXX-XXXXX-XXXXX-${groups.last}';
  }
  return 'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX';
}

String generateOdtXml({
  required String productId,
  required String channel,
  required String architecture,
  required String language,
  required String pidKey,
  required List<String> excludedApps,
}) {
  final buffer = StringBuffer()
    ..writeln('<Configuration>')
    ..writeln('  <Add OfficeClientEdition="$architecture" Channel="$channel">')
    ..write('    <Product ID="$productId"');
  final cleanKey = pidKey.trim().toUpperCase();
  if (cleanKey.isNotEmpty) {
    buffer.write(' PIDKEY="$cleanKey"');
  }
  buffer
    ..writeln('>')
    ..writeln('      <Language ID="$language" />');
  for (final app in excludedApps) {
    buffer.writeln('      <ExcludeApp ID="$app" />');
  }
  buffer
    ..writeln('    </Product>')
    ..writeln('  </Add>')
    ..writeln('  <Updates Enabled="TRUE" />')
    ..writeln('  <RemoveMSI />')
    ..writeln('  <Display Level="Full" AcceptEULA="TRUE" />')
    ..writeln('</Configuration>');
  return buffer.toString();
}

class OfficeForgeApp extends StatefulWidget {
  const OfficeForgeApp({super.key});

  @override
  State<OfficeForgeApp> createState() => _OfficeForgeAppState();
}

class _OfficeForgeAppState extends State<OfficeForgeApp> {
  bool _isDark = true;

  @override
  Widget build(BuildContext context) {
    final bg = _isDark ? const Color(0xFF14151F) : const Color(0xFFF3F4F8);
    final surface = _isDark ? const Color(0xFF1C1E2B) : Colors.white;
    final accent = const Color(0xFF8B5CF6);

    final theme = ThemeData(
      brightness: _isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: _isDark ? Brightness.dark : Brightness.light,
        surface: surface,
      ),
      useMaterial3: true,
    );

    return MaterialApp(
      title: 'OfficeForge',
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: OfficeForgeHome(
        isDark: _isDark,
        onToggleTheme: () => setState(() => _isDark = !_isDark),
      ),
    );
  }
}

class OfficeForgeHome extends StatefulWidget {
  const OfficeForgeHome({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
  });

  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  State<OfficeForgeHome> createState() => _OfficeForgeHomeState();
}

class _OfficeForgeHomeState extends State<OfficeForgeHome> {
  OfficeSuiteOption _selectedSuite = kOfficeSuites[1]; // LTSC 2024 default
  String _selectedChannel = kOfficeSuites[1].defaultChannel;
  String _architecture = '64';
  String _language = 'en-us';
  final Set<String> _enabledApps = {
    'Word',
    'Excel',
    'PowerPoint',
    'Outlook',
    'OneNote',
  };

  final TextEditingController _keyController = TextEditingController();
  bool? _isKeyValid;
  bool _isDeploying = false;
  bool _isActivating = false;
  Process? _activeProcess;
  double _progress = 0.0;
  String _engineState = 'Idle';
  String _activationStatus = 'PENDING DEPLOYMENT';
  final List<String> _logs = [
    '[RUST-ENGINE] Initialized OfficeForge v1.5.0',
    '[ODT] Ready to generate configuration.xml',
  ];

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  void _addLog(String line) {
    setState(() {
      _logs.add(line);
      if (_logs.length > 100) _logs.removeAt(0);
    });
  }

  void _validateKey() {
    final raw = _keyController.text;
    final ok = validateProductKeyFormat(raw);
    setState(() {
      _isKeyValid = ok;
      _activationStatus = ok ? 'KEY FORMAT VALID' : 'INVALID KEY FORMAT';
    });
    _addLog(
      ok
          ? '[KEYMGR] Validating product key: ${maskProductKey(raw)} -> VALID'
          : '[KEYMGR] Invalid key format. Expected XXXXX-XXXXX-XXXXX-XXXXX-XXXXX',
    );
  }

  void _generateXml() {
    final excluded = kAllApps.where((a) => !_enabledApps.contains(a)).toList();
    final xml = generateOdtXml(
      productId: _selectedSuite.productId,
      channel: _selectedChannel,
      architecture: _architecture,
      language: _language,
      pidKey: _keyController.text,
      excludedApps: excluded,
    );
    setState(() {
      _engineState = 'configuration.xml generated';
    });
    _addLog('[ODT] Generated configuration.xml (${xml.length} bytes)');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generated configuration.xml'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(
              xml,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<String?> _findOrDownloadOdt(Directory workDir) async {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final candidates = <String>[
      '$exeDir\\setup.exe',
      '$exeDir\\odt\\setup.exe',
      '${Directory.current.path}\\setup.exe',
      '${Directory.current.path}\\odt\\setup.exe',
      '${workDir.path}\\setup.exe',
    ];
    for (final path in candidates) {
      if (await File(path).exists()) {
        _addLog('[ODT] Found setup.exe at $path');
        return path;
      }
    }

    _addLog('[ODT] setup.exe not found locally. Downloading Microsoft ODT...');
    setState(() {
      _engineState = 'Downloading Microsoft ODT...';
      _progress = 0.15;
    });

    final odtInstaller = File('${workDir.path}\\odt_installer.exe');
    const odtUrl =
        'https://download.microsoft.com/download/2/7/A/27AF1BE6-DD20-4CB4-B154-EBAB8A7D4A7E/officedeploymenttool_18129-20158.exe';
    final dl = await Process.run('powershell', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-Command',
      "Invoke-WebRequest -Uri '$odtUrl' -OutFile '${odtInstaller.path}' -UseBasicParsing",
    ]);
    if (dl.exitCode != 0 || !await odtInstaller.exists()) {
      _addLog('[ERROR] Failed to download ODT: ${dl.stderr}'.trim());
      _addLog('[HINT] Place setup.exe next to office_forge.exe and retry.');
      return null;
    }

    _addLog('[ODT] Extracting setup.exe...');
    final ext = await Process.run(
      odtInstaller.path,
      ['/extract:${workDir.path}', '/quiet'],
    );
    if (ext.exitCode != 0) {
      _addLog('[ERROR] ODT extract failed (code ${ext.exitCode})');
      return null;
    }

    final extractedSetup = '${workDir.path}\\setup.exe';
    if (await File(extractedSetup).exists()) {
      _addLog('[ODT] Extracted setup.exe -> $extractedSetup');
      return extractedSetup;
    }
    _addLog('[ERROR] setup.exe missing after ODT extraction.');
    return null;
  }

  Future<void> _cancelSetup() async {
    _addLog('[DEPLOY] Cancelling setup and cleaning up processes...');
    final proc = _activeProcess;
    _activeProcess = null;

    if (Platform.isWindows) {
      if (proc != null) {
        try {
          await Process.run('taskkill', ['/F', '/T', '/PID', '${proc.pid}']);
        } catch (_) {}
      }
      try {
        await Process.run('sc', ['stop', 'ClickToRunSvc']);
      } catch (_) {}
      for (final img in [
        'setup.exe',
        'OfficeClickToRun.exe',
        'OfficeC2RClient.exe',
        'odt_installer.exe',
      ]) {
        try {
          await Process.run('taskkill', ['/F', '/IM', img, '/T']);
        } catch (_) {}
      }
    } else if (proc != null) {
      proc.kill(ProcessSignal.sigkill);
    }

    // Wait briefly for OS to release file handles before removing temp folder.
    await Future<void>.delayed(const Duration(milliseconds: 500));

    final workDir = Directory(
      '${Platform.environment['TEMP'] ?? '.'}\\OfficeForge_Deploy',
    );
    if (await workDir.exists()) {
      try {
        await workDir.delete(recursive: true);
        _addLog('[CLEANUP] Deleted ${workDir.path}');
      } catch (e) {
        _addLog('[WARN] Could not fully delete ${workDir.path}: $e');
      }
    }

    if (mounted) {
      setState(() {
        _isDeploying = false;
        _progress = 0.0;
        _engineState = 'Cancelled & cleaned up';
        _activationStatus = 'CANCELLED';
      });
    }
    _addLog('[DEPLOY] Setup cancelled by user.');
  }

  Future<void> _manualActivateKey() async {
    if (_isActivating || _isDeploying) return;
    final rawKey = _keyController.text.trim().toUpperCase();
    if (!validateProductKeyFormat(rawKey)) {
      _validateKey();
      return;
    }
    if (!Platform.isWindows) {
      _addLog('[ERROR] Activation is only supported on Windows.');
      return;
    }
    setState(() {
      _isActivating = true;
      _activationStatus = 'ACTIVATING...';
    });
    try {
      await _activateOfficeWithOspp(rawKey);
    } catch (e) {
      _addLog('[ERROR] Activation failed: $e');
      setState(() => _activationStatus = 'ACTIVATION ERROR');
    } finally {
      if (mounted) {
        setState(() => _isActivating = false);
      }
    }
  }

  Future<void> _uninstallAllOffice() async {
    if (_isDeploying || _isActivating) return;
    if (!Platform.isWindows) {
      _addLog('[ERROR] Office uninstall is only supported on Windows.');
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Uninstall All Office Versions?'),
        content: const Text(
          'This will run ODT <Remove All="TRUE" /> and <RemoveMSI /> to remove all installed Microsoft Office versions from this PC.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Uninstall All'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() {
      _isDeploying = true;
      _progress = 0.1;
      _engineState = 'Preparing uninstall_all.xml...';
      _activationStatus = 'UNINSTALLING...';
    });

    try {
      final workDir = Directory(
        '${Platform.environment['TEMP'] ?? '.'}\\OfficeForge_Deploy',
      );
      await workDir.create(recursive: true);

      const uninstallXml = '''<Configuration>
  <Remove All="TRUE" />
  <RemoveMSI />
  <Display Level="Full" AcceptEULA="TRUE" />
</Configuration>
''';
      final xmlFile = File('${workDir.path}\\uninstall_all.xml');
      await xmlFile.writeAsString(uninstallXml, encoding: utf8);
      _addLog('[UNINSTALL] Saved ${xmlFile.path}');

      final setupPath = await _findOrDownloadOdt(workDir);
      if (setupPath == null) {
        setState(() {
          _engineState = 'Failed (missing setup.exe)';
          _activationStatus = 'UNINSTALL FAILED - ODT MISSING';
          _progress = 0.0;
        });
        return;
      }

      setState(() {
        _engineState = 'Running ODT setup.exe /configure uninstall_all.xml...';
        _progress = 0.45;
      });
      _addLog('[UNINSTALL] Running: "$setupPath" /configure "${xmlFile.path}"');

      final proc = await Process.start(
        setupPath,
        ['/configure', xmlFile.path],
        runInShell: false,
      );
      _activeProcess = proc;
      proc.stdout.transform(utf8.decoder).listen((chunk) {
        final line = chunk.trim();
        if (line.isNotEmpty) _addLog('[ODT-OUT] $line');
      });
      proc.stderr.transform(utf8.decoder).listen((chunk) {
        final line = chunk.trim();
        if (line.isNotEmpty) _addLog('[ODT-ERR] $line');
      });

      final exitCode = await proc.exitCode;
      _activeProcess = null;
      _addLog('[UNINSTALL] setup.exe exited with code $exitCode');
      setState(() {
        _progress = exitCode == 0 ? 1.0 : 0.0;
        _engineState = exitCode == 0
            ? 'All Office versions removed'
            : 'Uninstall exited with code $exitCode';
        _activationStatus =
            exitCode == 0 ? 'UNINSTALLED' : 'UNINSTALL FAILED ($exitCode)';
      });
    } catch (e) {
      _addLog('[ERROR] Uninstall failed: $e');
      setState(() {
        _engineState = 'Error: $e';
        _activationStatus = 'UNINSTALL ERROR';
      });
    } finally {
      if (mounted) {
        setState(() => _isDeploying = false);
      }
    }
  }

  Future<void> _activateOfficeWithOspp(String key) async {
    final osppCandidates = <String>[
      r'C:\Program Files\Microsoft Office\Office16\ospp.vbs',
      r'C:\Program Files (x86)\Microsoft Office\Office16\ospp.vbs',
    ];
    String? osppPath;
    for (final p in osppCandidates) {
      if (await File(p).exists()) {
        osppPath = p;
        break;
      }
    }
    if (osppPath == null) {
      _addLog('[ACTIVATE] ospp.vbs not found. Skipping CLI activation.');
      return;
    }

    setState(() {
      _engineState = 'Installing product key & activating...';
      _progress = 0.85;
    });

    _addLog('[ACTIVATE] Executing ospp.vbs /inpkey:${maskProductKey(key)}');
    final inp = await Process.run('cscript', [
      '//nologo',
      osppPath,
      '/inpkey:$key',
    ]);
    final inpOut = '${inp.stdout}'.trim();
    if (inpOut.isNotEmpty) _addLog('[ACTIVATE] $inpOut');

    _addLog('[ACTIVATE] Executing ospp.vbs /act');
    final act = await Process.run('cscript', [
      '//nologo',
      osppPath,
      '/act',
    ]);
    final actOut = '${act.stdout}'.trim();
    if (actOut.isNotEmpty) _addLog('[ACTIVATE] $actOut');

    final ok = act.exitCode == 0 &&
        actOut.toLowerCase().contains('product activation successful');
    setState(() {
      _activationStatus = ok ? 'ACTIVATED' : 'ACTIVATION FINISHED (CHECK LOG)';
    });
  }

  Future<void> _deployAndInstall() async {
    if (_isDeploying) return;
    final rawKey = _keyController.text.trim().toUpperCase();
    if (rawKey.isNotEmpty && !validateProductKeyFormat(rawKey)) {
      _validateKey();
      return;
    }

    if (!Platform.isWindows) {
      _addLog('[ERROR] Office deployment is only supported on Windows.');
      return;
    }

    setState(() {
      _isDeploying = true;
      _progress = 0.05;
      _engineState = 'Preparing configuration.xml...';
      _activationStatus = 'DEPLOYING...';
    });

    try {
      final workDir =
          Directory('${Platform.environment['TEMP'] ?? '.'}\\OfficeForge_Deploy');
      await workDir.create(recursive: true);

      final excluded = kAllApps.where((a) => !_enabledApps.contains(a)).toList();
      final xml = generateOdtXml(
        productId: _selectedSuite.productId,
        channel: _selectedChannel,
        architecture: _architecture,
        language: _language,
        pidKey: rawKey,
        excludedApps: excluded,
      );
      final xmlFile = File('${workDir.path}\\configuration.xml');
      await xmlFile.writeAsString(xml, encoding: utf8);
      _addLog('[ODT] Saved ${xmlFile.path} (${xml.length} bytes)');

      final setupPath = await _findOrDownloadOdt(workDir);
      if (setupPath == null) {
        setState(() {
          _engineState = 'Failed (missing setup.exe)';
          _activationStatus = 'FAILED - ODT MISSING';
          _progress = 0.0;
        });
        return;
      }

      setState(() {
        _engineState = 'Running ODT setup.exe /configure...';
        _progress = 0.4;
      });
      _addLog('[DEPLOY] Running: "$setupPath" /configure "${xmlFile.path}"');

      final proc = await Process.start(
        setupPath,
        ['/configure', xmlFile.path],
        runInShell: false,
      );
      _activeProcess = proc;
      proc.stdout.transform(utf8.decoder).listen((chunk) {
        final line = chunk.trim();
        if (line.isNotEmpty) _addLog('[ODT-OUT] $line');
      });
      proc.stderr.transform(utf8.decoder).listen((chunk) {
        final line = chunk.trim();
        if (line.isNotEmpty) _addLog('[ODT-ERR] $line');
      });

      final exitCode = await proc.exitCode;
      _activeProcess = null;
      _addLog('[DEPLOY] setup.exe exited with code $exitCode');
      if (exitCode != 0) {
        setState(() {
          _engineState = 'Setup exited with code $exitCode';
          _activationStatus = 'DEPLOY FAILED ($exitCode)';
          _progress = 0.0;
        });
        return;
      }

      if (rawKey.isNotEmpty) {
        await _activateOfficeWithOspp(rawKey);
      } else {
        setState(() {
          _activationStatus = 'INSTALLED (NO KEY PROVIDED)';
        });
      }

      setState(() {
        _progress = 1.0;
        _engineState = 'Completed';
      });
    } catch (e) {
      _addLog('[ERROR] $e');
      setState(() {
        _engineState = 'Error: $e';
        _activationStatus = 'DEPLOY ERROR';
      });
    } finally {
      if (mounted) {
        setState(() => _isDeploying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final cardColor = isDark ? const Color(0xFF1C1E2B) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF2D3145) : const Color(0xFFD8DCE6);
    final accent = const Color(0xFF8B5CF6);
    final amber = const Color(0xFFF59E0B);

    return Scaffold(
      body: Column(
        children: [
          // Top Header Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: cardColor,
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: Row(
              children: [
                Icon(Icons.bolt, color: accent, size: 26),
                const SizedBox(width: 8),
                const Text(
                  'OfficeForge',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Text(
                  'v1.5.0',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
                const SizedBox(width: 14),
                _badge('RUST ENGINE: ACTIVE', amber),
                const SizedBox(width: 8),
                _badge('ODT v16.0', accent),
                const Spacer(),
                IconButton(
                  tooltip: isDark ? 'Switch to Light' : 'Switch to Dark',
                  onPressed: widget.onToggleTheme,
                  icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                ),
              ],
            ),
          ),

          // Main Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 900;
                  final left = _buildLeftColumn(cardColor, borderColor, accent);
                  final right =
                      _buildRightColumn(cardColor, borderColor, accent, amber);
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: left),
                        const SizedBox(width: 20),
                        Expanded(flex: 5, child: right),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      left,
                      const SizedBox(height: 20),
                      right,
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _card({
    required Color color,
    required Color borderColor,
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildLeftColumn(Color cardColor, Color borderColor, Color accent) {
    return _card(
      color: cardColor,
      borderColor: borderColor,
      title: 'DEPLOYMENT CONFIGURATION (ODT)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Office Suite Version',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kOfficeSuites.map((suite) {
              final selected = suite.id == _selectedSuite.id;
              return ChoiceChip(
                label: Text(suite.label),
                selected: selected,
                selectedColor: accent.withValues(alpha: 0.25),
                onSelected: (_) {
                  setState(() {
                    _selectedSuite = suite;
                    _selectedChannel = suite.defaultChannel;
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text(
            'App Components & Packages',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: kAllApps.map((app) {
              final enabled = _enabledApps.contains(app);
              return SizedBox(
                width: 160,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    setState(() {
                      if (enabled) {
                        _enabledApps.remove(app);
                      } else {
                        _enabledApps.add(app);
                      }
                    });
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: enabled,
                        activeColor: accent,
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _enabledApps.add(app);
                            } else {
                              _enabledApps.remove(app);
                            }
                          });
                        },
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          app,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedChannel,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Update Channel',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: kChannels
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedChannel = v);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _language,
                  decoration: const InputDecoration(
                    labelText: 'Language',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: kLanguages
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _language = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Architecture: ', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('x64 (Recommended)'),
                selected: _architecture == '64',
                onSelected: (_) => setState(() => _architecture = '64'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('x86'),
                selected: _architecture == '32',
                onSelected: (_) => setState(() => _architecture = '32'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: _isDeploying ? null : _deployAndInstall,
                icon: Icon(
                  _isDeploying ? Icons.hourglass_top : Icons.bolt,
                  size: 18,
                ),
                label: Text(
                  _isDeploying ? 'Deploying...' : 'Deploy & Install Suite',
                ),
              ),
              if (_isDeploying)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                  ),
                  onPressed: _cancelSetup,
                  icon: const Icon(Icons.cancel, size: 18),
                  label: const Text('Cancel Setup'),
                ),
              OutlinedButton(
                onPressed: _generateXml,
                child: const Text('Generate configuration.xml'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                ),
                onPressed: (_isDeploying || _isActivating)
                    ? null
                    : _uninstallAllOffice,
                icon: const Icon(Icons.delete_forever, size: 18),
                label: const Text('Uninstall All Office'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRightColumn(
    Color cardColor,
    Color borderColor,
    Color accent,
    Color amber,
  ) {
    return Column(
      children: [
        _card(
          color: cardColor,
          borderColor: amber.withValues(alpha: 0.6),
          title: 'Live Product Key & Activation Status',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'ACTIVATION STATUS: $_activationStatus',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: amber,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _keyController,
                      decoration: InputDecoration(
                        labelText: 'Product Key (XXXXX-XXXXX-XXXXX-XXXXX-XXXXX)',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: _isKeyValid == null
                            ? null
                            : Icon(
                                _isKeyValid!
                                    ? Icons.check_circle
                                    : Icons.error,
                                color: _isKeyValid! ? Colors.green : Colors.red,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _validateKey,
                    child: const Text('Validate Key'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                    onPressed:
                        (_isActivating || _isDeploying) ? null : _manualActivateKey,
                    icon: const Icon(Icons.vpn_key, size: 16),
                    label: Text(_isActivating ? 'Activating...' : 'Activate Key'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'License Type: ${_selectedSuite.licenseType}  •  Product ID: ${_selectedSuite.productId}',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _card(
          color: cardColor,
          borderColor: borderColor,
          title: 'Rust Engine Core & Progress Monitor',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(
                value: _progress,
                minHeight: 10,
                borderRadius: BorderRadius.circular(6),
                color: accent,
              ),
              const SizedBox(height: 8),
              Text(
                'Engine State: $_engineState',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                height: 160,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E1018),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListView.builder(
                  itemCount: _logs.length,
                  itemBuilder: (context, i) => Text(
                    _logs[i],
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: Color(0xFFCBD5E1),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
