import json,sys
g=json.load(open(sys.argv[1]))
c=g['client'][0]
o=f"""import 'package:firebase_core/firebase_core.dart';
class DefaultFirebaseOptions {{
  static const currentPlatform = FirebaseOptions(
    apiKey: '{c['api_key'][0]['current_key']}',
    appId: '{c['client_info']['mobilesdk_app_id']}',
    messagingSenderId: '{g['project_info']['project_number']}',
    projectId: '{g['project_info']['project_id']}',
    storageBucket: '{g['project_info'].get('storage_bucket','')}',
  );
}}
"""
open('app_src/lib/firebase_options.dart','w').write(o)
print('wrote app_src/lib/firebase_options.dart')
