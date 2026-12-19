
#include "flutter_nsd/flutter_nsd_plugin.h"



#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>
#include <sys/utsname.h>

// #include <flutter/method_channel.h>
// #include <flutter/standard_method_codec.h>
// #include <flutter/encodable_value.h>
 #include <flutter/plugin_registrar_linux.h>

#include <avahi-client/client.h>
#include <avahi-client/lookup.h>
#include <avahi-common/error.h>
#include <avahi-glib/glib-watch.h>

#include <memory>
#include <string>


struct AvahiGLibPoll;
struct AvahiClient;
struct AvahiServiceBrowser;

class FlutterNsdPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(
      flutter::PluginRegistrarLinux* registrar);

  FlutterNsdPlugin();
  virtual ~FlutterNsdPlugin();

  FlutterNsdPlugin(const FlutterNsdPlugin&) = delete;
  FlutterNsdPlugin& operator=(const FlutterNsdPlugin&) = delete;

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void StartDiscovery(const std::string& service_type);
  void StopDiscovery();

  std::unique_ptr<
      flutter::MethodChannel<flutter::EncodableValue>> channel_;

  AvahiGLibPoll* poll_;
  AvahiClient* client_;
  AvahiServiceBrowser* browser_;
};

FlutterNsdPlugin::FlutterNsdPlugin()
	: poll_(nullptr),
	  client_(nullptr),
	  browser_(nullptr) 
{}

FlutterNsdPlugin::~FlutterNsdPlugin() {
  StopDiscovery();
}

void FlutterNsdPlugin::RegisterWithRegistrar(
	flutter::PluginRegistrarLinux* registrar) {

  auto plugin = std::make_unique<FlutterNsdPlugin>();

  plugin->channel_ =
	  std::make_unique<
		  flutter::MethodChannel<flutter::EncodableValue>>(
			  registrar->messenger(),
			  "com.nimroddayan/flutter_nsd",
			  &flutter::StandardMethodCodec::GetInstance());

  plugin->channel_->SetMethodCallHandler(
	  [plugin_pointer = plugin.get()](
		  const auto& call,
		  auto result) {
		plugin_pointer->HandleMethodCall(
			call,
			std::move(result));
	  });

  registrar->AddPlugin(std::move(plugin));
}

void FlutterNsdPlugin::HandleMethodCall(
	const flutter::MethodCall<flutter::EncodableValue>& method_call,
	std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {

  if (method_call.method_name() == "startDiscovery") {

	const auto* args =
		std::get_if<flutter::EncodableMap>(
			method_call.arguments());

	if (!args) {
	  result->Error("1001", "Missing arguments");
	  return;
	}

	auto serviceTypeIt =
		args->find(flutter::EncodableValue("serviceType"));

	if (serviceTypeIt == args->end()) {
	  result->Error("1002", "Missing serviceType");
	  return;
	}

	auto serviceType =
		std::get<std::string>(serviceTypeIt->second);

	StartDiscovery(serviceType);

	result->Success();
	return;
  }

  if (method_call.method_name() == "stopDiscovery") {

	StopDiscovery();

	result->Success();
	return;
  }

  result->NotImplemented();
}

static void client_callback(
	AvahiClient* client,
	AvahiClientState state,
	void* userdata) {

  if (state == AVAHI_CLIENT_FAILURE) {
	g_warning(
	  "Avahi client failure: %s",
	  avahi_strerror(avahi_client_errno(client))
	);
  }
}

static void resolve_callback(
	AvahiServiceResolver* r,
	AvahiIfIndex interface,
	AvahiProtocol protocol,
	AvahiResolverEvent event,
	const char* name,
	const char* type,
	const char* domain,
	const char* host_name,
	const AvahiAddress* address,
	uint16_t port,
	AvahiStringList* txt,
	AvahiLookupResultFlags flags,
	void* userdata) {

  auto* plugin =
	  static_cast<FlutterNsdPlugin*>(userdata);

  if (event == AVAHI_RESOLVER_FOUND) {

	char addr[AVAHI_ADDRESS_STR_MAX];
	avahi_address_snprint(
		addr,
		sizeof(addr),
		address);

	flutter::EncodableMap result;

	result[flutter::EncodableValue("hostname")] =
		flutter::EncodableValue(host_name);

	result[flutter::EncodableValue("port")] =
		flutter::EncodableValue(static_cast<int>(port));

	result[flutter::EncodableValue("name")] =
		flutter::EncodableValue(name);

	flutter::EncodableList addresses;
	addresses.push_back(
		flutter::EncodableValue(addr));

	result[flutter::EncodableValue("hostAddresses")] =
		addresses;

	plugin->channel_->InvokeMethod(
		"onServiceResolved",
		std::make_unique<flutter::EncodableValue>(
			result));
  }

  avahi_service_resolver_free(r);
}

static void browser_callback(
	AvahiServiceBrowser* browser,
	AvahiIfIndex interface,
	AvahiProtocol protocol,
	AvahiBrowserEvent event,
	const char* name,
	const char* type,
	const char* domain,
	AvahiLookupResultFlags flags,
	void* userdata) {

  auto* plugin =
	  static_cast<FlutterNsdPlugin*>(userdata);

  switch (event) {

	case AVAHI_BROWSER_NEW:

	  avahi_service_resolver_new(
		  plugin->client_,
		  interface,
		  protocol,
		  name,
		  type,
		  domain,
		  AVAHI_PROTO_UNSPEC,
		  AvahiLookupFlags(0),
		  resolve_callback,
		  plugin);

	  break;

	case AVAHI_BROWSER_REMOVE: {

	  flutter::EncodableMap result;

	  result[flutter::EncodableValue("name")] =
		  flutter::EncodableValue(name);

	  plugin->channel_->InvokeMethod(
		  "onServiceLost",
		  std::make_unique<flutter::EncodableValue>(
			  result));

	  break;
	}

	default:
	  break;
  }
}

void FlutterNsdPlugin::StartDiscovery(
	const std::string& service_type) {

  if (browser_ != nullptr) {

	channel_->InvokeMethod(
		"onStartDiscoveryFailed",
		nullptr);

	return;
  }

  int error;

  poll_ = avahi_glib_poll_new(
	  nullptr,
	  G_PRIORITY_DEFAULT);

  client_ = avahi_client_new(
	  avahi_glib_poll_get(poll_),
	  AVAHI_CLIENT_NO_FAIL,
	  client_callback,
	  this,
	  &error);

  if (!client_) {

	channel_->InvokeMethod(
		"onStartDiscoveryFailed",
		nullptr);

	return;
  }

  browser_ = avahi_service_browser_new(
	  client_,
	  AVAHI_IF_UNSPEC,
	  AVAHI_PROTO_UNSPEC,
	  service_type.c_str(),
	  nullptr,
	  AvahiLookupFlags(0),
	  browser_callback,
	  this);

	if (!browser_) {

		channel_->InvokeMethod(
			"onStartDiscoveryFailed",
			nullptr);

		return;
	}
}

void FlutterNsdPlugin::StopDiscovery() {

  if (browser_) {
	avahi_service_browser_free(browser_);
	browser_ = nullptr;
  }

  if (client_) {
	avahi_client_free(client_);
	client_ = nullptr;
  }

  if (poll_) {
	avahi_glib_poll_free(poll_);
	poll_ = nullptr;
  }

  channel_->InvokeMethod(
	  "onDiscoveryStopped",
	  nullptr);
}

void flutter_nsd_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {

  FlutterNsdPlugin::RegisterWithRegistrar(
      FLUTTER_PLUGIN_REGISTRAR_LINUX(registrar));
}