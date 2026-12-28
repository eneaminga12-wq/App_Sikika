import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'api.dart';
import 'camera_page.dart';

const onDevice = kIsWeb && bool.fromEnvironment('SIKIKA_ON_DEVICE');
const teal = Color(0xff087e86),
    navy = Color(0xff123b4a),
    slate = Color(0xff526b76),
    border = Color(0xffdbe5e8);
const labelList = [
  'A',
  'B',
  'C',
  'D',
  'E',
  'F',
  'G',
  'H',
  'I',
  'J',
  'K',
  'L',
  'M',
  'N',
  'O',
  'P',
  'Q',
  'R',
  'S',
  'T',
  'U',
  'V',
  'W',
  'X',
  'Y',
  'Z',
  'HELP',
  'YES',
  'NO',
  'WATER',
  'PAIN',
  'DOCTOR',
  'MEDICINE',
  'EMERGENCY',
  'STOP',
  'FOOD',
  'TOILET',
  'THANK YOU',
  'CUSTOM',
];
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SikikaApp());
}

class SikikaApp extends StatelessWidget {
  const SikikaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SIKIKA',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: teal,
            primary: teal,
            surface: Colors.white,
          ),
          scaffoldBackgroundColor: const Color(0xfff3f7f8),
          textTheme: const TextTheme(
            bodyMedium: TextStyle(fontSize: 16),
            titleLarge: TextStyle(fontWeight: FontWeight.w700, color: navy),
            titleMedium: TextStyle(fontWeight: FontWeight.w700, color: navy),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xfff7fafb),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: border),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 50),
              side: const BorderSide(color: border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: navy,
            elevation: 0,
          ),
          navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: Colors.white,
            indicatorColor: Color(0xffd7efed),
          ),
        ),
        home: const Home(),
      );
}

class ChatEntry {
  ChatEntry(this.text, this.patient, this.sw) : at = DateTime.now();
  final String text;
  final bool patient, sw;
  final DateTime at;
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  bool sw = false,
      patient = true,
      busy = false,
      connected = false,
      consent = false,
      largeText = false,
      contrast = false,
      listening = false;
  String? error;
  String? resultText, resultDetail;
  bool accepted = false;
  bool spelling = false;
  String label = 'A', split = 'train';
  double speechRate = .5;
  Map<String, dynamic>? status, evaluation;
  final draft = TextEditingController(),
      participant = TextEditingController(text: 'p01'),
      custom = TextEditingController();
  final url = TextEditingController(
    text: const String.fromEnvironment(
      'SIKIKA_API_URL',
      defaultValue: kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000',
    ),
  );
  final token = TextEditingController();
  final history = <ChatEntry>[];
  final tts = FlutterTts(), speech = SpeechToText();
  final picker = ImagePicker();
  ApiClient? api;
  bool starting = false;
  String tr(String en, String swa) => sw ? swa : en;
  bool get trained => status?['trained'] == true && status?['stale'] != true;
  bool get detectorReady => status?['detector_ready'] == true;
  @override
  void initState() {
    super.initState();
    draft.addListener(_draftChanged);
    if (onDevice) _startOnDevice();
  }

  void _draftChanged() {
    if (mounted) setState(() {});
  }

  void notify(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            behavior: SnackBarBehavior.floating,
            width: wide ? 480 : null,
            duration: const Duration(seconds: 3),
          ),
        );
    }
  }

  @override
  void dispose() {
    draft.removeListener(_draftChanged);
    draft.dispose();
    participant.dispose();
    custom.dispose();
    url.dispose();
    token.dispose();
    tts.stop().catchError((_) => null);
    speech.cancel().catchError((_) {});
    api?.close();
    super.dispose();
  }

  void goto(int n) {
    if (listening) {
      speech.stop();
      listening = false;
    }
    setState(() => tab = n);
    if (n == 1 && connected) _refresh(quiet: true);
  }

  Future<void> _connect() async {
    if (busy) return;
    if (token.text.trim().isEmpty) {
      notify(
        tr(
          'Copy the API token from the Python terminal.',
          'Nakili tokeni ya API kutoka terminal ya Python.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final next = SikikaApi(baseUrl: url.text.trim(), token: token.text.trim());
    try {
      final s = await next.get('/api/status');
      if (!mounted) {
        next.close();
        return;
      }
      api?.close();
      api = next;
      setState(() {
        connected = true;
        status = s;
        resultText = null;
        resultDetail = null;
        evaluation = null;
      });
      notify(tr('Backend connected.', 'Backend imeunganishwa.'));
    } catch (e) {
      next.close();
      if (mounted) {
        api?.close();
        api = null;
        setState(() {
          connected = false;
          status = null;
          error = e.toString();
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _startOnDevice() async {
    if (starting) return;
    starting = true;
    error = null;
    final next = OnDeviceApi();
    try {
      final s = await next.get('/api/status');
      if (!mounted) return;
      api = next;
      setState(() {
        connected = true;
        status = s;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => starting = false);
    }
  }

  Future<void> _refresh({bool quiet = false}) async {
    if (api == null || busy) return;
    try {
      final s = await api!.get('/api/status');
      if (mounted) {
        setState(() {
          status = s;
          connected = true;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          connected = false;
          error = e.toString();
        });
      }
      if (!quiet) notify(e.toString());
    }
  }

  Future<bool> _permission({bool training = false}) async {
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(
              tr('Permission to process a sign', 'Ruhusa ya kuchakata ishara'),
            ),
            content: Text(
              onDevice
                  ? tr(
                      'Your image is processed on this device and is not uploaded. Do not use real patient information. Continue only with the signer’s consent.',
                      'Picha yako inachakatwa kwenye kifaa hiki na haitumwi mtandaoni. Usiweke taarifa halisi za mgonjwa. Endelea kwa ridhaa ya mtumiaji.',
                    )
                  : training
                      ? tr(
                          'Use verified, consented research examples only. The photo is processed by your local Python backend. Only hand features and an anonymous code are saved.',
                          'Tumia mifano iliyothibitishwa yenye ridhaa. Backend ya Python itachakata picha na kuhifadhi alama za mkono na nambari ya siri pekee.',
                        )
                      : tr(
                          'Your image will be sent to your configured backend for processing. Do not use real patient information. Continue only with the signer’s consent.',
                          'Picha itatumwa kwenye backend uliyoweka ili kuchakatwa. Usiweke taarifa halisi za mgonjwa. Endelea kwa ridhaa ya mtumiaji.',
                        ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(tr('Cancel', 'Ghairi')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('Continue', 'Endelea')),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<Uint8List?> _getImage(bool camera) async {
    if (camera) {
      return Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(builder: (_) => CapturePage(sw: sw)),
      );
    }
    final f = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 88,
    );
    return f?.readAsBytes();
  }

  Future<void> recognize(bool camera) async {
    if (!connected || !trained || !detectorReady || api == null || busy) return;
    if (!await _permission()) return;
    if (!mounted) return;
    try {
      final bytes = await _getImage(camera);
      if (bytes == null || !mounted) return;
      setState(() {
        busy = true;
        error = null;
        accepted = false;
        resultText = tr('Processing sign…', 'Inachakata ishara…');
        resultDetail = null;
      });
      final p = await api!.upload('/api/ai/predict', bytes, {
        'consent': 'true',
      });
      if (!mounted) return;
      if (p['recognized'] == true) {
        final text = (sw ? p['text_sw'] : p['text_en'])?.toString() ??
            p['label'].toString();
        final appended = spelling && RegExp(r'^[A-Z]$').hasMatch(text)
            ? draft.text + text
            : text;
        draft.text =
            appended.length > 300 ? appended.substring(0, 300) : appended;
        setState(() {
          accepted = true;
          resultText = text;
          resultDetail = tr(
            'Experimental match. Edit the draft, then confirm.',
            'Matokeo ya majaribio. Hariri ujumbe kisha thibitisha.',
          );
        });
      } else {
        final reason = p['reason'];
        setState(() {
          accepted = false;
          resultText = tr('Sign not recognized', 'Ishara haijatambuliwa');
          resultDetail = reason == 'model_stale'
              ? tr('Retrain the updated dataset.', 'Fundisha upya modeli.')
              : reason == 'no_single_hand'
                  ? tr(
                      'Show exactly one visible hand.',
                      'Onyesha mkono mmoja unaoonekana wazi.',
                    )
                  : tr(
                      'No suggestion added. Try again or use text.',
                      'Hakuna pendekezo. Jaribu tena au tumia maandishi.',
                    );
        });
        if (reason == 'model_stale') {
          final next = await api!.get('/api/status');
          if (mounted) setState(() => status = next);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          accepted = false;
          resultText = tr('Unable to recognize', 'Imeshindwa kutambua');
          resultDetail = e.toString();
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> collect(bool camera) async {
    if (busy || !connected || !detectorReady || !consent || api == null) return;
    final actualLabel =
        label == 'CUSTOM' ? custom.text.trim().toUpperCase() : label;
    final person = participant.text.trim(), kind = split;
    if (actualLabel.isEmpty || person.length < 2) {
      notify(
        tr(
          'Enter a label and anonymous participant code.',
          'Weka lebo na nambari ya mshiriki.',
        ),
      );
      return;
    }
    try {
      final bytes = await _getImage(camera);
      if (bytes == null || !mounted) return;
      setState(() {
        busy = true;
        error = null;
      });
      await api!.upload('/api/training/sample', bytes, {
        'label': actualLabel,
        'participant': person,
        'split': kind,
        'consent': 'true',
      });
      final next = await api!.get('/api/status');
      if (mounted) {
        setState(() {
          status = next;
          evaluation = null;
        });
        notify(
          tr(
            'Sample saved. Change your pose for the next example.',
            'Mfano umehifadhiwa. Badili mkao kwa mfano unaofuata.',
          ),
        );
      }
    } catch (e) {
      notify(e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _train(bool evaluate) async {
    if (api == null || busy || !connected) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await api!.post(
        evaluate ? '/api/training/evaluate' : '/api/training/train',
      );
      final next = await api!.get('/api/status');
      if (mounted) {
        setState(() {
          status = next;
          evaluation = evaluate ? response : null;
        });
        notify(
          evaluate
              ? tr('Evaluation complete.', 'Tathmini imekamilika.')
              : tr(
                  'Experimental model trained.',
                  'Modeli ya majaribio imefundishwa.',
                ),
        );
      }
    } catch (e) {
      notify(e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> speak(String text, bool kiswahili) async {
    if (text.trim().isEmpty) return;
    try {
      String lang = kiswahili ? 'sw-TZ' : 'en-US';
      dynamic available = await tts.isLanguageAvailable(lang);
      if (available != true && kIsWeb) {
        if (kiswahili) lang = 'sw';
        if (!kiswahili) lang = 'en';
        available = await tts.isLanguageAvailable(lang);
        if (available != true) {
          // Browser voice lists can load late.
          await Future<void>.delayed(const Duration(milliseconds: 400));
          available = await tts.isLanguageAvailable(lang);
        }
      }
      if (available != true) {
        notify(
          tr(
            'This language voice is not installed on your device.',
            'Sauti ya lugha hii haijawekwa kwenye kifaa.',
          ),
        );
        return;
      }
      await tts.setLanguage(lang);
      await tts.setSpeechRate(kIsWeb ? speechRate * 2 : speechRate);
      await tts.stop();
      await tts.speak(text);
    } catch (e) {
      notify(tr('Speech output unavailable.', 'Sauti haipatikani.'));
    }
  }

  Future<void> dictate() async {
    if (listening) {
      await speech.stop();
      if (mounted) setState(() => listening = false);
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Voice input', 'Ingizo la sauti')),
        content: Text(
          tr(
            'Your device’s speech service may transmit audio. Use demonstration content only, never sensitive patient details.',
            'Huduma ya sauti inaweza kutuma sauti. Tumia mifano isiyo na taarifa nyeti za mgonjwa.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr('Cancel', 'Ghairi')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('Continue', 'Endelea')),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      final ok = await speech.initialize(
        onError: (e) {
          if (mounted) {
            setState(() => listening = false);
            notify(
              tr('Voice input unavailable.', 'Ingizo la sauti halipatikani.'),
            );
          }
        },
        onStatus: (s) {
          if (mounted && ['done', 'notListening'].contains(s)) {
            setState(() => listening = false);
          }
        },
      );
      if (!ok) {
        notify(
          tr(
            'Voice input not supported. Type a message instead.',
            'Ingizo la sauti halitumiki. Andika ujumbe.',
          ),
        );
        return;
      }
      final locales = kIsWeb ? const <LocaleName>[] : await speech.locales();
      final matches = locales
          .where((l) => l.localeId.toLowerCase().startsWith(sw ? 'sw' : 'en'))
          .toList();
      // Browsers only report their default locale, so request the chosen one.
      final localeId = kIsWeb
          ? (sw ? 'sw-TZ' : 'en-US')
          : matches.isEmpty
              ? null
              : matches.first.localeId;
      if (localeId == null) {
        notify(
          tr(
            'No speech input language available.',
            'Lugha ya kutambua sauti haipatikani.',
          ),
        );
        return;
      }
      if (!mounted) return;
      setState(() => listening = true);
      await speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          partialResults: true,
        ),
        onResult: (r) {
          if (mounted) {
            draft.text = r.recognizedWords.length > 300
                ? r.recognizedWords.substring(0, 300)
                : r.recognizedWords;
            setState(() {
              accepted = false;
              resultText = tr('Voice captured', 'Sauti imenaswa');
              resultDetail = tr(
                'Review the transcription.',
                'Hakiki maandishi.',
              );
            });
          }
        },
      );
    } catch (e) {
      if (mounted) setState(() => listening = false);
      notify(tr('Voice input could not start.', 'Ingizo la sauti limekataa.'));
    }
  }

  void confirmMessage() {
    if (draft.text.trim().isEmpty) return;
    final text = draft.text.trim();
    setState(() {
      history.add(ChatEntry(text, patient, sw));
      resultText = null;
      resultDetail = null;
      accepted = false;
    });
    draft.clear();
    notify(tr('Message confirmed.', 'Ujumbe umethibitishwa.'));
  }

  Future<void> clearHistory() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Clear this session?', 'Futa kikao hiki?')),
        content: Text(
          tr(
            'This removes the local conversation, not training data.',
            'Hii itafuta mazungumzo, si data za mafunzo.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr('Cancel', 'Ghairi')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('Clear', 'Futa')),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      setState(() => history.clear());
      draft.clear();
    }
  }

  Widget heading(String title, String desc) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: navy,
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7,
            ),
          ),
          const SizedBox(height: 6),
          Text(desc, style: const TextStyle(color: slate, height: 1.35)),
        ],
      );
  Widget panel({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) =>
      Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: contrast ? navy : border,
            width: contrast ? 2 : 1,
          ),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      );
  Widget title(IconData icon, String name, {String? desc}) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xffe6f4f2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: teal),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 18,
                    color: navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (desc != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      desc,
                      style: const TextStyle(fontSize: 14, color: slate),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
  Widget notice(
    String main,
    String detail, {
    bool caution = false,
    Widget? action,
  }) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: caution ? const Color(0xfffff4e5) : const Color(0xffe9f6f4),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              caution ? Icons.info_outline : Icons.verified_outlined,
              color: caution ? const Color(0xff996016) : teal,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    main,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(detail,
                      style: const TextStyle(color: slate, fontSize: 14)),
                  if (action != null) action,
                ],
              ),
            ),
          ],
        ),
      );
  Widget gap([double h = 15]) => SizedBox(height: h);

  // One column on phones; two side-by-side columns on wide screens.
  Widget responsive(List<Widget> first, List<Widget> second) {
    Widget col(List<Widget> c) => Semantics(
          container: wide,
          explicitChildNodes: wide,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: c,
          ),
        );
    if (!wide) return col([...first, gap(), ...second]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: col(first)),
        const SizedBox(width: 18),
        Expanded(child: col(second)),
      ],
    );
  }

  bool get wide => MediaQuery.sizeOf(context).width >= 960;
  List<({IconData icon, String en, String swa})> get phrases => patient
      ? [
          (
            icon: Icons.water_drop_outlined,
            en: 'I need water',
            swa: 'Nahitaji maji',
          ),
          (
            icon: Icons.favorite_border,
            en: 'I am in pain',
            swa: 'Nina maumivu',
          ),
          (
            icon: Icons.front_hand_outlined,
            en: 'I need help',
            swa: 'Nahitaji msaada',
          ),
          (
            icon: Icons.medical_services_outlined,
            en: 'I need a doctor',
            swa: 'Nahitaji daktari',
          ),
          (icon: Icons.check_circle_outline, en: 'Yes', swa: 'Ndiyo'),
          (icon: Icons.cancel_outlined, en: 'No', swa: 'Hapana'),
          (
            icon: Icons.medication_outlined,
            en: 'I need my medicine',
            swa: 'Nahitaji dawa yangu',
          ),
          (
            icon: Icons.warning_amber_rounded,
            en: 'I need urgent help',
            swa: 'Nahitaji msaada wa haraka',
          ),
        ]
      : [
          (
            icon: Icons.chat_bubble_outline,
            en: 'How can I help you?',
            swa: 'Ninaweza kukusaidiaje?',
          ),
          (
            icon: Icons.favorite_border,
            en: 'Where does it hurt?',
            swa: 'Unaumwa wapi?',
          ),
          (
            icon: Icons.water_drop_outlined,
            en: 'Would you like water?',
            swa: 'Unahitaji maji?',
          ),
          (
            icon: Icons.check_circle_outline,
            en: 'Do you understand?',
            swa: 'Unaelewa?',
          ),
          (
            icon: Icons.pause_circle_outline,
            en: 'Please wait',
            swa: 'Tafadhali subiri',
          ),
          (
            icon: Icons.people_outline,
            en: 'I will call an interpreter',
            swa: 'Nitamwita mkalimani',
          ),
        ];
  Widget communicate() {
    final canRecognize = connected && trained && detectorReady && !busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          tr('Communication studio', 'Kituo cha mawasiliano'),
          tr(
            'Every sign matters. Communicate through signs, text and voice.',
            'Kila ishara ina maana. Wasiliana kwa ishara, maandishi na sauti.',
          ),
        ),
        gap(),
        if (onDevice && !connected)
          _onDeviceNotice()
        else if (!connected)
          notice(
            tr('Connect the AI backend', 'Unganisha backend ya AI'),
            tr(
              'Text and quick phrases work now. Open Settings to connect the Python server.',
              'Maandishi na sentensi za haraka zinafanya kazi. Fungua mipangilio ili kuunganisha seva.',
            ),
            action: TextButton(
              onPressed: busy ? null : () => goto(3),
              child: Text(tr('Open settings', 'Fungua mipangilio')),
            ),
            caution: true,
          )
        else if (!trained || !detectorReady)
          notice(
            tr('Sign recognition not ready', 'Utambuzi bado hauko tayari'),
            tr(
              'Collect real examples and train the model or use text.',
              'Kusanya mifano halisi na fundisha modeli au tumia maandishi.',
            ),
            action: TextButton(
              onPressed: busy ? null : () => goto(1),
              child: Text(tr('Open training', 'Fungua mafunzo')),
            ),
            caution: true,
          )
        else
          notice(
            tr('Experimental AI ready', 'AI ya majaribio iko tayari'),
            tr(
              'Review every match. This is not a medical interpreter.',
              'Hakiki kila jibu. Hii si mkalimani wa kitabibu.',
            ),
          ),
        gap(),
        responsive(
          [
            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Who is speaking?', 'Nani anazungumza?'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: navy,
                    ),
                  ),
                  gap(10),
                  Row(
                    children: [
                      Expanded(
                        child: patient
                            ? FilledButton(
                                onPressed: () => setState(() => patient = true),
                                child: Text(tr('Patient', 'Mgonjwa')),
                              )
                            : OutlinedButton(
                                onPressed: () => setState(() => patient = true),
                                child: Text(tr('Patient', 'Mgonjwa')),
                              ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: !patient
                            ? FilledButton(
                                onPressed: () =>
                                    setState(() => patient = false),
                                child: Text(tr('Health worker', 'Mhudumu')),
                              )
                            : OutlinedButton(
                                onPressed: () =>
                                    setState(() => patient = false),
                                child: Text(tr('Health worker', 'Mhudumu')),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            gap(),
            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title(
                    Icons.photo_camera_outlined,
                    tr('Sign input', 'Ingizo la ishara'),
                    desc: tr(
                      'Use one verified static hand sign.',
                      'Tumia ishara tuli iliyothibitishwa.',
                    ),
                  ),
                  gap(12),
                  Container(
                    height: 178,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: navy,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: const Color(0xff315c68),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.videocam_outlined,
                            size: 31,
                            color: Colors.white,
                          ),
                        ),
                        gap(10),
                        Text(
                          connected && trained && detectorReady
                              ? tr('Ready when you are', 'Tayari kuanza')
                              : tr('Sign input not ready',
                                  'Ingizo la ishara haliko tayari'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                        gap(5),
                        Text(
                          connected && trained && detectorReady
                              ? tr(
                                  'Capture a sign to recognize it.',
                                  'Nasa ishara ili kuitambua.',
                                )
                              : tr(
                                  'Train a model first, or type your message.',
                                  'Fundisha modeli kwanza, au andika ujumbe wako.',
                                ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xffc5dcdc),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  gap(12),
                  FilledButton.icon(
                    onPressed: canRecognize ? () => recognize(true) : null,
                    icon: const Icon(Icons.camera_alt_outlined),
                    label:
                        Text(tr('Recognize with camera', 'Tambua kwa kamera')),
                  ),
                  gap(8),
                  OutlinedButton.icon(
                    onPressed: canRecognize ? () => recognize(false) : null,
                    icon: const Icon(Icons.photo_library_outlined),
                    label:
                        Text(tr('Recognize from image', 'Tambua kutoka picha')),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: spelling,
                    onChanged:
                        busy ? null : (v) => setState(() => spelling = v),
                    title: Text(tr('Fingerspell A–Z', 'Tahajia A–Z')),
                    subtitle: Text(
                      tr(
                        'Append recognized letters to the draft.',
                        'Ongeza herufi zilizotambuliwa kwenye ujumbe.',
                      ),
                    ),
                  ),
                  if (spelling)
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: draft.text.length < 300
                              ? () => draft.text = draft.text + ' '
                              : null,
                          icon: const Icon(Icons.space_bar),
                          label: Text(tr('Space', 'Nafasi')),
                        ),
                        OutlinedButton.icon(
                          onPressed: draft.text.isNotEmpty
                              ? () => draft.text = draft.text.substring(
                                    0,
                                    draft.text.length - 1,
                                  )
                              : null,
                          icon: const Icon(Icons.backspace_outlined),
                          label: Text(tr('Delete letter', 'Futa herufi')),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
          [
            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title(
                    Icons.translate,
                    tr('Translation output', 'Matokeo ya tafsiri'),
                    desc: tr(
                      'Review and correct before confirming.',
                      'Hakiki na sahihisha kabla ya kuthibitisha.',
                    ),
                  ),
                  gap(12),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: accepted
                          ? const Color(0xffe4f7ed)
                          : const Color(0xfff3f7f8),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          accepted
                              ? Icons.check_circle_outline
                              : Icons.chat_bubble_outline,
                          color: accepted ? teal : slate,
                          size: 28,
                        ),
                        gap(8),
                        Text(
                          resultText ??
                              tr('Waiting for a message', 'Inasubiri ujumbe'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: accepted ? 24 : 17,
                            fontWeight: FontWeight.w700,
                            color: navy,
                          ),
                        ),
                        if (resultDetail != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              resultDetail!,
                              textAlign: TextAlign.center,
                              style:
                                  const TextStyle(color: slate, fontSize: 14),
                            ),
                          ),
                      ],
                    ),
                  ),
                  gap(12),
                  TextField(
                    controller: draft,
                    maxLength: 300,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: tr('Your message', 'Ujumbe wako'),
                      hintText: tr(
                        'Type or edit a message…',
                        'Andika au hariri ujumbe…',
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => dictate(),
                          icon: Icon(listening ? Icons.stop : Icons.mic_none),
                          label: Text(
                            listening
                                ? tr('Stop', 'Simama')
                                : tr('Dictate', 'Tamka'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: draft.text.trim().isEmpty
                              ? null
                              : () => speak(draft.text, sw),
                          icon: const Icon(Icons.volume_up_outlined),
                          label: Text(tr('Read aloud', 'Soma')),
                        ),
                      ),
                    ],
                  ),
                  gap(8),
                  FilledButton.icon(
                    onPressed:
                        draft.text.trim().isEmpty ? null : confirmMessage,
                    icon: const Icon(Icons.check),
                    label: Text(tr('Confirm message', 'Thibitisha ujumbe')),
                  ),
                ],
              ),
            ),
            gap(),
            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title(
                    Icons.grid_view_rounded,
                    tr('Quick phrases', 'Sentensi za haraka'),
                  ),
                  gap(12),
                  LayoutBuilder(
                    builder: (c, box) => Wrap(
                      spacing: 9,
                      runSpacing: 9,
                      children: phrases
                          .map(
                            (p) => SizedBox(
                              width: (box.maxWidth - 9) / 2,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: () {
                                  draft.text = sw ? p.swa : p.en;
                                  setState(() {
                                    accepted = false;
                                    resultText = tr(
                                      'Phrase selected',
                                      'Sentensi imechaguliwa',
                                    );
                                    resultDetail = tr(
                                      'Review your message, then confirm.',
                                      'Hakiki ujumbe wako, kisha thibitisha.',
                                    );
                                  });
                                  notify(
                                    tr(
                                      'Phrase added to your message.',
                                      'Sentensi imeongezwa kwenye ujumbe.',
                                    ),
                                  );
                                },
                                child: Row(
                                  children: [
                                    Icon(p.icon, size: 19, color: teal),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        sw ? p.swa : p.en,
                                        style: const TextStyle(
                                          color: navy,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
            gap(),
            panel(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(
                        'Confirmed messages: ${history.length}',
                        'Ujumbe uliothibitishwa: ${history.length}',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => goto(2),
                    child: Text(tr('View history', 'Historia')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget metric(String key, String value, IconData icon) => panel(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: teal, size: 22),
            gap(8),
            Text(
              value,
              style: const TextStyle(
                color: navy,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(key, style: const TextStyle(color: slate, fontSize: 13)),
          ],
        ),
      );
  Widget training() {
    final rows = (status?['labels'] as List?) ?? [];
    final min = (status?['min_per_label'] as int?) ?? 5;
    final trainLabels =
        rows.where((r) => ((r as Map)['train'] as int) > 0).toList();
    final canTrain = connected &&
        detectorReady &&
        !busy &&
        trainLabels.length >= 2 &&
        trainLabels.every((r) => (r as Map)['train'] >= min);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          tr('AI training studio', 'Kituo cha mafunzo ya AI'),
          tr(
            'Collect verified samples, train, and evaluate.',
            'Kusanya mifano iliyothibitishwa, fundisha na pima.',
          ),
        ),
        gap(),
        notice(
          tr(
            'Research only: static one-hand signs',
            'Utafiti: ishara tuli za mkono mmoja',
          ),
          tr(
            'A–Z labels are not a verified TSL alphabet. Use consented examples from sign-language experts. Moving and two-hand signs are unsupported.',
            'Lebo A–Z si alfabeti ya TSL iliyothibitishwa. Tumia mifano yenye ridhaa kutoka kwa wataalamu. Ishara za mwendo na mikono miwili bado hazitumiki.',
          ),
          caution: true,
        ),
        gap(),
        if (onDevice && !connected)
          _onDeviceNotice()
        else if (!connected)
          notice(
            tr('Backend not connected', 'Backend haijaunganishwa'),
            tr(
              'Connect the Python service to begin training.',
              'Unganisha huduma ya Python ili kuanza.',
            ),
            action: TextButton(
              onPressed: () => goto(3),
              child: Text(tr('Settings', 'Mipangilio')),
            ),
            caution: true,
          ),
        if (onDevice && connected && !detectorReady)
          notice(
            tr('Hand detector unavailable', 'Kitambua mkono hakipatikani'),
            tr(
              'Check your internet connection and try again.',
              'Hakiki mtandao wako kisha jaribu tena.',
            ),
            action: TextButton(
              onPressed: () => _refresh(),
              child: Text(tr('Try again', 'Jaribu tena')),
            ),
            caution: true,
          )
        else if (connected && !detectorReady)
          notice(
            tr('Hand detector unavailable', 'Kitambua mkono hakipatikani'),
            tr(
              'Run the backend setup to download the MediaPipe file.',
              'Endesha setup ya backend ili kupakua faili la MediaPipe.',
            ),
            caution: true,
          ),
        gap(8),
        responsive(
          [
            Row(
              children: [
                Expanded(
                  child: metric(
                    tr('Training', 'Mafunzo'),
                    '${status?['train_count'] ?? 0}',
                    Icons.layers_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: metric(
                    tr('Testing', 'Majaribio'),
                    '${status?['test_count'] ?? 0}',
                    Icons.fact_check_outlined,
                  ),
                ),
              ],
            ),
          ],
          [
            Row(
              children: [
                Expanded(
                  child: metric(
                    tr('Trained labels', 'Lebo'),
                    '${(status?['trained_labels'] as List?)?.length ?? 0}',
                    Icons.front_hand_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: metric(
                    tr('Test result', 'Tathmini'),
                    evaluation == null
                        ? '—'
                        : '${((evaluation!['accuracy'] as num) * 100).toStringAsFixed(1)}%',
                    Icons.bar_chart,
                  ),
                ),
              ],
            ),
          ],
        ),
        gap(),
        responsive(
          [
            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title(
                    Icons.add_a_photo_outlined,
                    tr('Collect samples', 'Kusanya mifano'),
                    desc: tr(
                      'Use different people, angles and lighting.',
                      'Tumia watu, pembe na mwanga tofauti.',
                    ),
                  ),
                  gap(14),
                  DropdownButtonFormField<String>(
                    value: label,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: tr('Gesture label', 'Lebo ya ishara'),
                    ),
                    items: labelList
                        .map(
                          (l) => DropdownMenuItem(
                            value: l,
                            child: Text(
                              l == 'CUSTOM'
                                  ? tr('Custom label', 'Lebo nyingine')
                                  : l,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged:
                        busy ? null : (v) => setState(() => label = v ?? 'A'),
                  ),
                  if (label == 'CUSTOM')
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: TextField(
                        controller: custom,
                        maxLength: 40,
                        decoration: InputDecoration(
                          labelText: tr('Custom label', 'Lebo nyingine'),
                        ),
                      ),
                    ),
                  gap(12),
                  TextField(
                    controller: participant,
                    enabled: !busy,
                    maxLength: 30,
                    decoration: InputDecoration(
                      labelText: tr(
                        'Anonymous participant code',
                        'Nambari ya mshiriki',
                      ),
                      helperText: tr(
                        'Ex: p01 for train, p02 for test. Never a real name.',
                        'Mfano: p01 mafunzo, p02 majaribio. Si jina halisi.',
                      ),
                      helperMaxLines: 2,
                    ),
                  ),
                  gap(10),
                  DropdownButtonFormField<String>(
                    value: split,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: tr('Sample type', 'Aina ya mfano'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'train',
                        child: Text(tr('Training', 'Mafunzo')),
                      ),
                      DropdownMenuItem(
                        value: 'test',
                        child: Text(
                          tr(
                            'Testing (different person)',
                            'Majaribio (mtu tofauti)',
                          ),
                        ),
                      ),
                    ],
                    onChanged: busy
                        ? null
                        : (v) => setState(() => split = v ?? 'train'),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: consent,
                    onChanged: busy
                        ? null
                        : (v) => setState(() => consent = v ?? false),
                    title: Text(
                      tr(
                        'I have permission and verified the sign label.',
                        'Nina ridhaa na nimehakiki lebo ya ishara.',
                      ),
                      style: const TextStyle(fontSize: 14),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  FilledButton.icon(
                    onPressed: connected && detectorReady && consent && !busy
                        ? () => collect(true)
                        : null,
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(tr('Capture sample', 'Nasa mfano')),
                  ),
                  gap(8),
                  OutlinedButton.icon(
                    onPressed: connected && detectorReady && consent && !busy
                        ? () => collect(false)
                        : null,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(tr('Upload sample', 'Pakia mfano')),
                  ),
                ],
              ),
            ),
          ],
          [
            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title(
                    Icons.storage_outlined,
                    tr('Dataset & model', 'Data na modeli'),
                    desc: tr(
                      'Minimum: $min training images for each of 2+ labels.',
                      'Angalau picha $min kwa kila lebo mbili au zaidi.',
                    ),
                  ),
                  gap(12),
                  if (rows.isEmpty)
                    Text(
                      tr('No samples collected yet.', 'Hakuna mifano bado.'),
                      style: const TextStyle(color: slate),
                    ),
                  for (final item in rows)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item['label'].toString(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${item['train']} ${tr('train', 'mafunzo')} · ${item['test']} ${tr('test', 'majaribio')}',
                      ),
                    ),
                  gap(10),
                  FilledButton.icon(
                    onPressed: canTrain ? () => _train(false) : null,
                    icon: const Icon(Icons.psychology_outlined),
                    label: Text(tr('Train model', 'Fundisha modeli')),
                  ),
                  gap(8),
                  OutlinedButton.icon(
                    onPressed: connected &&
                            trained &&
                            !busy &&
                            (status?['test_count'] ?? 0) > 0
                        ? () => _train(true)
                        : null,
                    icon: const Icon(Icons.bar_chart),
                    label: Text(
                      tr(
                        'Evaluate on test samples',
                        'Pima kwa mifano ya majaribio',
                      ),
                    ),
                  ),
                  if (status?['stale'] == true)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        tr(
                          'Training data changed. Retrain before recognition.',
                          'Data za mafunzo zimebadilika. Fundisha upya modeli.',
                        ),
                        style: const TextStyle(color: Color(0xffad6418)),
                      ),
                    ),
                  if (evaluation != null) ...[
                    gap(12),
                    notice(
                      '${evaluation!['correct']} / ${evaluation!['total']} ${tr('correct', 'sahihi')}',
                      tr(
                        'Held-out sample result, not clinical accuracy.',
                        'Matokeo ya majaribio, si usahihi wa kitabibu.',
                      ),
                    ),
                    gap(8),
                    for (final e in (evaluation!['matrix'] as Map).entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          '${e.key}: ${(e.value as Map).entries.map((v) => '${v.key} ${v.value}').join(' · ')}',
                          style: const TextStyle(color: slate),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget conversation() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading(
            tr('Session history', 'Historia ya kikao'),
            tr(
              'Confirmed messages on this device only.',
              'Ujumbe uliothibitishwa kwenye kifaa hiki.',
            ),
          ),
          gap(),
          if (history.isEmpty)
            panel(
              child: Column(
                children: [
                  const Icon(Icons.chat_bubble_outline, size: 42, color: slate),
                  gap(),
                  Text(
                    tr(
                      'No confirmed messages yet.',
                      'Hakuna ujumbe uliothibitishwa bado.',
                    ),
                  ),
                  gap(),
                  FilledButton(
                    onPressed: () => goto(0),
                    child: Text(tr('Start communication', 'Anza mawasiliano')),
                  ),
                ],
              ),
            )
          else ...[
            OutlinedButton.icon(
              onPressed: clearHistory,
              icon: const Icon(Icons.delete_outline),
              label: Text(tr('Clear session', 'Futa kikao')),
            ),
            gap(),
            for (final m in history.reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: panel(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: const Color(0xffe5f3f2),
                        child: Icon(
                          m.patient
                              ? Icons.person_outline
                              : Icons.medical_services_outlined,
                          color: teal,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.patient
                                  ? tr('Patient', 'Mgonjwa')
                                  : tr('Health worker', 'Mhudumu'),
                              style:
                                  const TextStyle(color: slate, fontSize: 13),
                            ),
                            gap(3),
                            Text(
                              m.text,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: navy,
                                fontSize: 18,
                              ),
                            ),
                            Text(
                              TimeOfDay.fromDateTime(m.at).format(context),
                              style:
                                  const TextStyle(color: slate, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => speak(m.text, m.sw),
                        icon: const Icon(Icons.volume_up_outlined),
                        tooltip: tr('Read aloud', 'Soma kwa sauti'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      );
  Widget _onDeviceNotice() => starting
      ? notice(
          tr('Preparing sign recognition', 'Inaandaa utambuzi wa ishara'),
          tr(
            'Text and quick phrases work while the hand detector loads.',
            'Maandishi na sentensi za haraka zinafanya kazi wakati kitambua mkono kinapakia.',
          ),
        )
      : notice(
          tr('Sign recognition unavailable', 'Utambuzi wa ishara haupatikani'),
          error ??
              tr(
                'Text and quick phrases still work.',
                'Maandishi na sentensi za haraka bado zinafanya kazi.',
              ),
          action: TextButton(
            onPressed: () => setState(_startOnDevice),
            child: Text(tr('Try again', 'Jaribu tena')),
          ),
          caution: true,
        );

  Future<void> _clearDataset() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete training data?', 'Futa data za mafunzo?')),
        content: Text(
          tr(
            'This permanently removes the samples and trained model saved in this browser.',
            'Hii itafuta kabisa mifano na modeli iliyohifadhiwa kwenye kivinjari hiki.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr('Cancel', 'Ghairi')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('Delete', 'Futa')),
          ),
        ],
      ),
    );
    if (yes != true || api == null || !mounted) return;
    setState(() => busy = true);
    try {
      await api!.post('/api/training/clear');
      final next = await api!.get('/api/status');
      if (mounted) {
        setState(() {
          status = next;
          evaluation = null;
          resultText = null;
          resultDetail = null;
          accepted = false;
        });
        notify(tr('Training data deleted.', 'Data za mafunzo zimefutwa.'));
      }
    } catch (e) {
      notify(e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _onDeviceSettings() => panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title(
              Icons.verified_user_outlined,
              tr('On-device recognition', 'Utambuzi kwenye kifaa'),
              desc: tr(
                'Images are processed in this browser. Only hand features and anonymous codes are saved here.',
                'Picha huchakatwa kwenye kivinjari hiki. Alama za mkono na nambari za siri pekee ndizo huhifadhiwa hapa.',
              ),
            ),
            gap(10),
            Text(
              starting
                  ? tr('Loading hand detector…', 'Inapakia kitambua mkono…')
                  : connected && detectorReady
                      ? tr('Hand detector ready', 'Kitambua mkono kiko tayari')
                      : tr('Hand detector unavailable',
                          'Kitambua mkono hakipatikani'),
              style: TextStyle(
                color: connected && detectorReady ? teal : slate,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!starting && !(connected && detectorReady))
              TextButton(
                onPressed: () => setState(_startOnDevice),
                child: Text(tr('Try again', 'Jaribu tena')),
              ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Color(0xffa53d3d))),
            gap(10),
            OutlinedButton.icon(
              onPressed: connected &&
                      !busy &&
                      ((status?['train_count'] ?? 0) > 0 ||
                          (status?['test_count'] ?? 0) > 0)
                  ? _clearDataset
                  : null,
              icon: const Icon(Icons.delete_outline),
              label: Text(tr('Delete training data', 'Futa data za mafunzo')),
            ),
          ],
        ),
      );

  Widget settings() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading(
            tr('Settings', 'Mipangilio'),
            onDevice
                ? tr(
                    'Manage recognition and personalize SIKIKA.',
                    'Simamia utambuzi na badilisha SIKIKA ikufae.',
                  )
                : tr(
                    'Connect your AI service and personalize SIKIKA.',
                    'Unganisha huduma ya AI na badilisha SIKIKA ikufae.',
                  ),
          ),
          gap(),
          if (onDevice)
            _onDeviceSettings()
          else
            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title(
                    Icons.dns_outlined,
                    tr('Python backend', 'Backend ya Python'),
                    desc: tr(
                      'Run the server on your computer first.',
                      'Washa seva kwenye kompyuta kwanza.',
                    ),
                  ),
                  gap(14),
                  TextField(
                    controller: url,
                    enabled: !busy,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: tr('Server URL', 'Anwani ya seva'),
                      helperText: 'Emulator: 10.0.2.2 · USB: 127.0.0.1',
                      helperMaxLines: 2,
                    ),
                  ),
                  gap(12),
                  TextField(
                    controller: token,
                    enabled: !busy,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: tr('API token', 'Tokeni ya API'),
                      helperText: tr(
                        'Copy from the backend terminal.',
                        'Nakili kutoka terminal ya backend.',
                      ),
                    ),
                  ),
                  gap(12),
                  FilledButton.icon(
                    onPressed: busy ? null : _connect,
                    icon: const Icon(Icons.link),
                    label: Text(tr('Connect backend', 'Unganisha backend')),
                  ),
                  if (connected) ...[
                    gap(10),
                    Text(
                      tr('Connected to SIKIKA API', 'Imeunganishwa na API'),
                      style: const TextStyle(
                        color: teal,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => _refresh(),
                      child: Text(tr('Refresh status', 'Onyesha hali')),
                    ),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        error!,
                        style: const TextStyle(color: Color(0xffa53d3d)),
                      ),
                    ),
                ],
              ),
            ),
          gap(),
          panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title(
                  Icons.accessibility_new,
                  tr('Language & accessibility', 'Lugha na ufikivu'),
                ),
                gap(10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Kiswahili'),
                  subtitle: const Text('English / Kiswahili'),
                  value: sw,
                  onChanged: (v) => setState(() => sw = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Larger text', 'Maandishi makubwa')),
                  value: largeText,
                  onChanged: (v) => setState(() => largeText = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('High contrast', 'Utofauti wa juu')),
                  value: contrast,
                  onChanged: (v) => setState(() => contrast = v),
                ),
                Text(
                  tr('Speech speed', 'Kasi ya sauti'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: speechRate,
                  min: .3,
                  max: .7,
                  divisions: 4,
                  label: speechRate.toStringAsFixed(1),
                  onChanged: (v) => setState(() => speechRate = v),
                ),
              ],
            ),
          ),
          gap(),
          notice(
            tr('Research use only', 'Kwa utafiti pekee'),
            onDevice
                ? tr(
                    'SIKIKA assists healthcare communication; it is not a clinical or medical interpreter. Session messages stay in memory. Training features stay in this browser.',
                    'SIKIKA husaidia mawasiliano ya huduma za afya, si mkalimani wa kitabibu. Ujumbe unabaki kwenye kumbukumbu ya muda; alama za mafunzo hubaki kwenye kivinjari hiki.',
                  )
                : tr(
                    'SIKIKA assists healthcare communication; it is not a clinical or medical interpreter. Session messages stay in memory. Verified training features are stored by the backend.',
                    'SIKIKA husaidia mawasiliano ya huduma za afya, si mkalimani wa kitabibu. Ujumbe unabaki kwenye kumbukumbu ya muda; alama za mafunzo huhifadhiwa na backend.',
                  ),
            caution: true,
          ),
        ],
      );
  @override
  Widget build(BuildContext context) {
    final views = [communicate, training, conversation, settings];
    final original = MediaQuery.textScalerOf(context).scale(1);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(original * (largeText ? 1.15 : 1)),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: teal,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.front_hand_outlined,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 9),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SIKIKA.',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                      color: navy,
                    ),
                  ),
                  Text(
                    'Kila Ishara Ina Sauti',
                    style: TextStyle(fontSize: 11, color: slate),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => setState(() => sw = !sw),
              icon: const Icon(Icons.language, size: 20),
              label: Text(sw ? 'SW' : 'EN'),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (busy) const LinearProgressIndicator(minHeight: 3),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(tab),
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: wide && tab < 2 ? 1120 : 650,
                      ),
                      child: views[tab](),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: ColoredBox(
          color: Colors.white,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: busy ? (_) {} : goto,
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.chat_bubble_outline),
                    selectedIcon: const Icon(Icons.chat_bubble),
                    label: tr('Talk', 'Wasiliana'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.psychology_outlined),
                    selectedIcon: const Icon(Icons.psychology),
                    label: tr('AI training', 'Mafunzo'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.history),
                    label: tr('History', 'Historia'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.settings_outlined),
                    selectedIcon: const Icon(Icons.settings),
                    label: tr('Settings', 'Mipangilio'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
