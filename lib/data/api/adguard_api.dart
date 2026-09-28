import 'package:dio/dio.dart';

import 'clients_api.dart';
import 'dhcp_api.dart';
import 'filtering_api.dart';
import 'global_api.dart';
import 'profile_api.dart';
import 'querylog_api.dart';
import 'rewrite_api.dart';
import 'security_api.dart';
import 'stats_api.dart';
import 'tls_api.dart';

class AdGuardApi {
  AdGuardApi(this.dio)
      : global = GlobalApi(dio),
        stats = StatsApi(dio),
        queryLog = QueryLogApi(dio),
        filtering = FilteringApi(dio),
        clients = ClientsApi(dio),
        rewrite = RewriteApi(dio),
        security = SecurityApi(dio),
        dhcp = DhcpApi(dio),
        tls = TlsApi(dio),
        profile = ProfileApi(dio);

  final Dio dio;
  final GlobalApi global;
  final StatsApi stats;
  final QueryLogApi queryLog;
  final FilteringApi filtering;
  final ClientsApi clients;
  final RewriteApi rewrite;
  final SecurityApi security;
  final DhcpApi dhcp;
  final TlsApi tls;
  final ProfileApi profile;
}
