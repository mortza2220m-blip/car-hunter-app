import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'شکارچی ماشین',
      theme: ThemeData(primarySwatch: Colors.blue),
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const LoginScreen(),
    );
  }
}

class ApiService {
  static const String baseUrl = 'http://127.0.0.1:3000';
  static Future<Map<String, dynamic>> requestOtp(String phone) async {
    final res = await http.post(Uri.parse('$baseUrl/auth/request-otp'),
      headers: {'Content-Type': 'application/json'}, body: jsonEncode({'phone': phone}));
    return jsonDecode(utf8.decode(res.bodyBytes));
  }
  static Future<Map<String, dynamic>> verifyOtp(String phone, String code) async {
    final res = await http.post(Uri.parse('$baseUrl/auth/verify-otp'),
      headers: {'Content-Type': 'application/json'}, body: jsonEncode({'phone': phone, 'code': code}));
    return jsonDecode(utf8.decode(res.bodyBytes));
  }
  static Future<List<dynamic>> getListings() async {
    final res = await http.get(Uri.parse('$baseUrl/listings'));
    return jsonDecode(utf8.decode(res.bodyBytes));
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _otpSent = false;
  bool _loading = false;
  String? _devCode;

  void _sendOtp() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.requestOtp(_phoneCtrl.text);
      setState(() { _otpSent = true; _devCode = res['devCode']; });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('کد ارسال شد: $_devCode')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('خطا در ارتباط با سرور')));
    }
    setState(() => _loading = false);
  }

  void _verifyOtp() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.verifyOtp(_phoneCtrl.text, _codeCtrl.text);
      if (res['accessToken'] != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', res['accessToken']);
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کد اشتباه است')));
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ورود به شکارچی ماشین')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.directions_car, size: 80, color: Colors.blue),
            const SizedBox(height: 30),
            TextField(
              controller: _phoneCtrl, enabled: !_otpSent, keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'شماره موبایل (مثلا 09121234567)', border: OutlineInputBorder()),
            ),
            if (_otpSent) ...[
              const SizedBox(height: 15),
              TextField(
                controller: _codeCtrl, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'کد ۶ رقمی', border: OutlineInputBorder()),
              ),
            ],
            const SizedBox(height: 20),
            _loading ? const CircularProgressIndicator() : ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: _otpSent ? _verifyOtp : _sendOtp,
              child: Text(_otpSent ? 'تایید و ورود' : 'دریافت کد'),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<dynamic> _listings = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _loadData(); }

  void _loadData() async {
    try { final data = await ApiService.getListings(); setState(() => _listings = data); } catch (e) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('آگهی‌های خودرو'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData)
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator()) : ListView.builder(
        itemCount: _listings.length,
        itemBuilder: (context, i) {
          final item = _listings[i];
          return Card(
            margin: const EdgeInsets.all(8),
            child: ListTile(
              leading: const Icon(Icons.directions_car, size: 40, color: Colors.blue),
              title: Text(item['title'] ?? 'بدون نام'),
              subtitle: Text('${item['city']} - قیمت: ${item['price']} تومان'),
              trailing: item['isBelowMarket'] == true
                  ? const Chip(label: Text('زیر قیمت بازار', style: TextStyle(color: Colors.white, fontSize: 10)), backgroundColor: Colors.green) : null,
            ),
          );
        },
      ),
    );
  }
}
