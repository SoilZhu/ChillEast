import 'dart:io';

import 'package:args/args.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:chilleast_server/chilleast_server.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main(List<String> arguments) async {
  final parser = ArgParser()
    ..addOption(
      'host',
      defaultsTo: '127.0.0.1',
      help: 'Loopback host interface to bind the HTTP server to.',
    )
    ..addOption(
      'port',
      abbr: 'p',
      defaultsTo: '8080',
      help: 'TCP port to listen on.',
    )
    ..addOption(
      'token',
      help: 'Optional local IPC guard token (or CHILLEAST_LOCAL_TOKEN env var).',
    )
    ..addFlag(
      'restrict-cors',
      defaultsTo: false,
      negatable: true,
      help: 'Restrict CORS Access-Control-Allow-Origin to loopback origins.',
    )
    ..addFlag(
      'mock',
      defaultsTo: true,
      negatable: true,
      help: 'Use deterministic MockElectricityGateway instead of live upstream.',
    )
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Show usage information.',
    );

  final ArgResults args;
  try {
    args = parser.parse(arguments);
  } on FormatException catch (e) {
    stderr.writeln('Argument error: ${e.message}');
    stderr.writeln(parser.usage);
    exitCode = 64;
    return;
  }

  if (args.flag('help')) {
    stdout.writeln('ChillEast local campus HTTP server');
    stdout.writeln(parser.usage);
    return;
  }

  final host = args.option('host')!;
  if (!isLoopbackHost(host)) {
    stderr.writeln(
      'Security error: chilleast_server is local-only and refuses non-loopback '
      'host "$host". Use 127.0.0.1, localhost, or ::1.',
    );
    exitCode = 64;
    return;
  }

  final rawPort = args.option('port')!;
  final port = int.tryParse(rawPort);
  if (port == null || port < 0 || port > 65535) {
    stderr.writeln('Invalid --port value: $rawPort (expected 0..65535)');
    exitCode = 64;
    return;
  }

  final localToken =
      args.option('token') ?? Platform.environment['CHILLEAST_LOCAL_TOKEN'];
  final restrictCors = args.flag('restrict-cors');

  final useMock = args.flag('mock');
  if (!useMock) {
    stderr.writeln(
      'Live mode (--no-mock) requires a host-provided ElectricityGateway '
      'with campus authentication context. Run with --mock (default) for '
      'local standalone verification.',
    );
    exitCode = 64;
    return;
  }

  final gateway = MockElectricityGateway();
  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addHandler(
        createCampusServerHandler(
          electricityGateway: gateway,
          localToken: localToken,
          restrictCorsToLocalhost: restrictCors,
        ),
      );

  final server = await shelf_io.serve(handler, host, port);
  stdout.writeln(
    'chilleast_server listening on http://${server.address.host}:${server.port} '
    '(mock=$useMock)',
  );

  ProcessSignal.sigint.watch().listen((_) async {
    await server.close(force: true);
    exit(0);
  });
}
