// Farmer Marketplace — Flutter MVP (single-file main.dart)
// ------------------------------------------------------
// Features included:
// - Register & Login (phone + password)
// - Browse product listings (GET /api/products)
// - Create listing (POST /api/products) for farmers (uses JWT)
// - Stores JWT token with SharedPreferences
// - Minimal, self-contained for quick testing against the provided Node/Express backend
//
// HOW TO USE:
// 1. Ensure the backend (Express API) is running at API_BASE (default below is http://10.0.2.2:5000 for Android emulator).
//    If you run the backend on localhost and test on Android emulator, use 10.0.2.2. For iOS simulator use http://localhost:5000.
// 2. Create a new Flutter project and replace lib/main.dart with this file.
// 3. Add dependencies in pubspec.yaml:
//    http: ^0.13.6
//    shared_preferences: ^2.0.15
// 4. flutter pub get
// 5. flutter run

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// Change this to match your backend URL
const String API_BASE = 'http://10.0.2.2:5000/api';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Farmer Marketplace',
      theme: ThemeData(primarySwatch: Colors.green),
      home: SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Future<void> checkAuth() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('fm_token');
    final userJson = prefs.getString('fm_user');
    if (token != null && userJson != null) {
      final user = jsonDecode(userJson);
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen(token: token, authUser: user)));
    } else {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen()));
    }
  }

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 500), () => checkAuth());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

// Models
class Product {
  final String id;
  final String title;
  final String description;
  final num quantity;
  final String unit;
  final num price;
  final String location;
  final Map farmer;

  Product({required this.id, required this.title, required this.description, required this.quantity, required this.unit, required this.price, required this.location, required this.farmer});

  factory Product.fromJson(Map json) {
    return Product(
      id: json['_id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      quantity: json['quantity'] ?? 0,
      unit: json['unit'] ?? '',
      price: json['price'] ?? 0,
      location: json['location'] ?? '',
      farmer: json['farmer'] ?? {},
    );
  }
}

// Home Screen with Tabs: Browse, Create (if logged in)
class HomeScreen extends StatefulWidget {
  final String? token;
  final Map? authUser;
  HomeScreen({this.token, this.authUser});

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  List<Product> _products = [];
  bool _loading = false;
  String? _token;
  Map? _authUser;

  @override
  void initState() {
    super.initState();
    _token = widget.token;
    _authUser = widget.authUser;
    fetchListings();
  }

  Future<void> fetchListings() async {
    setState(() => _loading = true);
    try {
      final res = await http.get(Uri.parse('$API_BASE/products'));
      final data = jsonDecode(res.body);
      if (data['ok'] == true) {
        final list = (data['products'] as List).map((p) => Product.fromJson(p)).toList();
        setState(() => _products = list);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to fetch listings')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Network error')));
    } finally {
      setState(() => _loading = false);
    }
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  void _openAuth() async {
    final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => AuthScreen()));
    if (result != null && result is Map) {
      setState(() {
        _token = result['token'];
        _authUser = result['user'];
      });
      fetchListings();
    }
  }

  void _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('fm_token');
    await prefs.remove('fm_user');
    setState(() { _token = null; _authUser = null; });
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      BrowseTab(products: _products, loading: _loading, onRefresh: fetchListings),
      CreateListingTab(token: _token, onCreated: fetchListings),
      ProfileTab(token: _token, authUser: _authUser, onLogin: _openAuth, onLogout: _logout)
    ];

    return Scaffold(
      appBar: AppBar(title: Text('Farmer Marketplace')),
      body: tabs[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Icon(Icons.list), label: 'Browse'),
          BottomNavigationBarItem(icon: Icon(Icons.add_box), label: 'Create'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.green[800],
        onTap: _onItemTapped,
      ),
    );
  }
}

class BrowseTab extends StatelessWidget {
  final List<Product> products;
  final bool loading;
  final Future<void> Function() onRefresh;
  BrowseTab({required this.products, required this.loading, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: loading
          ? Center(child: CircularProgressIndicator())
          : products.isEmpty
              ? ListView(children: [Center(child: Padding(padding: EdgeInsets.all(20), child: Text('No listings yet. Pull to refresh.')))])
              : ListView.builder(
                  itemCount: products.length,
                  itemBuilder: (context, i) {
                    final p = products[i];
                    return Card(
                      margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        title: Text('${p.title} — ${p.quantity} ${p.unit}'),
                        subtitle: Text('${p.description}\nPrice: ${p.price} • Location: ${p.location}'),
                        isThreeLine: true,
                        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('${p.price} ETB')]),
                      ),
                    );
                  },
                ),
    );
  }
}

class CreateListingTab extends StatefulWidget {
  final String? token;
  final Future<void> Function() onCreated;
  CreateListingTab({this.token, required this.onCreated});

  @override
  _CreateListingTabState createState() => _CreateListingTabState();
}

class _CreateListingTabState extends State<CreateListingTab> {
  final _formKey = GlobalKey<FormState>();
  String title = '';
  String description = '';
  num quantity = 0;
  String unit = 'kg';
  num price = 0;
  String location = '';
  bool _submitting = false;

  Future<void> submit() async {
    if (widget.token == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Please login as a farmer to create listings')));
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() => _submitting = true);
    try {
      final res = await http.post(Uri.parse('$API_BASE/products'), headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${widget.token}'
      }, body: jsonEncode({'title': title, 'description': description, 'quantity': quantity, 'unit': unit, 'price': price, 'location': location}));
      final data = jsonDecode(res.body);
      if (data['ok'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Listing created')));
        _formKey.currentState!.reset();
        widget.onCreated();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['error'] ?? 'Failed')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Network error')));
    } finally {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(12),
      child: widget.token == null
          ? Center(child: Text('Please login to create listings (Profile tab)'))
          : Form(
              key: _formKey,
              child: ListView(
                children: [
                  TextFormField(decoration: InputDecoration(labelText: 'Title'), onSaved: (v) => title = v ?? '', validator: (v) => v == null || v.isEmpty ? 'Required' : null),
                  TextFormField(decoration: InputDecoration(labelText: 'Description'), onSaved: (v) => description = v ?? '', maxLines: 3),
                  TextFormField(decoration: InputDecoration(labelText: 'Quantity'), keyboardType: TextInputType.number, onSaved: (v) => quantity = num.tryParse(v ?? '0') ?? 0, validator: (v) => v == null || v.isEmpty ? 'Required' : null),
                  TextFormField(decoration: InputDecoration(labelText: 'Unit (e.g., kg)'), onSaved: (v) => unit = v ?? 'kg'),
                  TextFormField(decoration: InputDecoration(labelText: 'Price'), keyboardType: TextInputType.number, onSaved: (v) => price = num.tryParse(v ?? '0') ?? 0, validator: (v) => v == null || v.isEmpty ? 'Required' : null),
                  TextFormField(decoration: InputDecoration(labelText: 'Location'), onSaved: (v) => location = v ?? ''),
                  SizedBox(height: 12),
                  ElevatedButton(onPressed: _submitting ? null : submit, child: _submitting ? CircularProgressIndicator(color: Colors.white) : Text('Create Listing'))
                ],
              ),
            ),
    );
  }
}

class ProfileTab extends StatelessWidget {
  final String? token;
  final Map? authUser;
  final VoidCallback onLogin;
  final VoidCallback onLogout;
  ProfileTab({this.token, this.authUser, required this.onLogin, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    if (token == null || authUser == null) {
      return Center(child: ElevatedButton(onPressed: onLogin, child: Text('Login / Register')));
    }

    return Padding(
      padding: EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Logged in as', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 8),
        Text('${authUser!['name'] ?? '-'} (${authUser!['role'] ?? '-'})'),
        SizedBox(height: 12),
        Text('Phone: ${authUser!['phone'] ?? '-'}'),
        SizedBox(height: 24),
        ElevatedButton(onPressed: onLogout, child: Text('Logout'))
      ]),
    );
  }
}

// Auth screen: contains tabs for Register and Login
class AuthScreen extends StatefulWidget {
  @override
  _AuthScreenState createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegister = true;
  final _regKey = GlobalKey<FormState>();
  final _loginKey = GlobalKey<FormState>();
  String rname = '', rphone = '', rpassword = '', rrole = 'farmer', rlocation = '';
  String lphone = '', lpassword = '';
  bool _submitting = false;

  Future<void> register() async {
    if (!_regKey.currentState!.validate()) return;
    _regKey.currentState!.save();
    setState(() => _submitting = true);
    try {
      final res = await http.post(Uri.parse('$API_BASE/register'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'name': rname, 'phone': rphone, 'password': rpassword, 'role': rrole, 'location': rlocation}));
      final data = jsonDecode(res.body);
      if (data['ok'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Registered successfully. Please login.')));
        setState(() => _isRegister = false);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['error'] ?? 'Registration failed')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Network error')));
    } finally {
      setState(() => _submitting = false);
    }
  }

  Future<void> login() async {
    if (!_loginKey.currentState!.validate()) return;
    _loginKey.currentState!.save();
    setState(() => _submitting = true);
    try {
      final res = await http.post(Uri.parse('$API_BASE/login'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'phone': lphone, 'password': lpassword}));
      final data = jsonDecode(res.body);
      if (data['ok'] == true) {
        final token = data['token'];
        final user = data['user'];
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('fm_token', token);
        await prefs.setString('fm_user', jsonEncode(user));
        Navigator.pop(context, {'token': token, 'user': user});
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['error'] ?? 'Login failed')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Network error')));
    } finally {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isRegister ? 'Register' : 'Login')),
      body: Padding(
        padding: EdgeInsets.all(12),
        child: _isRegister ? Form(
          key: _regKey,
          child: ListView(children: [
            TextFormField(decoration: InputDecoration(labelText: 'Name'), validator: (v) => v==null||v.isEmpty?'Required':null, onSaved: (v)=>rname=v!),
            TextFormField(decoration: InputDecoration(labelText: 'Phone'), validator: (v) => v==null||v.isEmpty?'Required':null, onSaved: (v)=>rphone=v!),
            TextFormField(decoration: InputDecoration(labelText: 'Password'), obscureText: true, validator: (v) => v==null||v.length<4?'Min 4 chars':null, onSaved: (v)=>rpassword=v!),
            DropdownButtonFormField(value: rrole, items: ['farmer','buyer'].map((r)=>DropdownMenuItem(child: Text(r), value: r)).toList(), onChanged: (v)=>rrole=v as String),
            TextFormField(decoration: InputDecoration(labelText: 'Location'), onSaved: (v)=>rlocation=v ?? ''),
            SizedBox(height:12),
            ElevatedButton(onPressed: _submitting?null:register, child: _submitting?CircularProgressIndicator(color:Colors.white):Text('Register')),
            TextButton(onPressed: ()=>setState(()=>_isRegister=false), child: Text('Already have an account? Login'))
          ]),
        ) : Form(
          key: _loginKey,
          child: ListView(children: [
            TextFormField(decoration: InputDecoration(labelText: 'Phone'), validator: (v) => v==null||v.isEmpty?'Required':null, onSaved: (v)=>lphone=v!),
            TextFormField(decoration: InputDecoration(labelText: 'Password'), obscureText: true, validator: (v) => v==null||v.isEmpty?'Required':null, onSaved: (v)=>lpassword=v!),
            SizedBox(height:12),
            ElevatedButton(onPressed: _submitting?null:login, child: _submitting?CircularProgressIndicator(color:Colors.white):Text('Login')),
            TextButton(onPressed: ()=>setState(()=>_isRegister=true), child: Text('Create an account'))
          ]),
        ),
      ),
    );
  }
}

// End of file
