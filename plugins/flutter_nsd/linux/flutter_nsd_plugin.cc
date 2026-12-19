#include "include/flutter_nsd/flutter_nsd_plugin.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>
#include <sys/utsname.h>

#include <memory>
#include <string>
#include <map>
#include <vector>

// Avahi Client Headers
#include <avahi-client/client.h>
#include <avahi-client/lookup.h>
#include <avahi-common/error.h>
#include <avahi-common/malloc.h>
#include <avahi-glib/glib-watch.h>

#define FLUTTER_NSD_PLUGIN(obj) \
  (G_TYPE_CHECK_INSTANCE_CAST((obj), flutter_nsd_plugin_get_type(), \
                              FlutterNsdPlugin))

struct _FlutterNsdPlugin {
  GObject parent_instance;
  FlMethodChannel* channel;

  AvahiGLibPoll* poll;
  AvahiClient* client;
  AvahiServiceBrowser* browser;
};

G_DEFINE_TYPE(FlutterNsdPlugin, flutter_nsd_plugin, g_object_get_type())

// Structure to pass data safely across threads into the GLib Main Loop
struct ThreadSafeDispatchData {
  FlMethodChannel* channel;
  std::string method_name;
  FlValue* payload; // Will pass ownership
};

// GLib Idle Callback running explicitly on the Main Thread
static gboolean dispatch_to_main_thread_cb(gpointer user_data) {
  auto* data = static_cast<ThreadSafeDispatchData*>(user_data);
  
//   if (data->channel != nullptr) {
//     fl_method_channel_invoke_method(data->channel, data->method_name.c_str(), 
//                                     data->payload, nullptr, nullptr, nullptr);
//   }

//   if (data->payload != nullptr) {
//     fl_value_unref(data->payload);
//   }

	if (data->channel != nullptr) {
    	// CRITICAL: We pass data->payload, and let the channel take care of reference cleaning inside its internal pipeline
    	fl_method_channel_invoke_method(data->channel, 
                                    data->method_name.c_str(), 
                                    data->payload, 
                                    nullptr, // No reply callback expected
                                    nullptr, // No reply userdata needed
                                    nullptr);
  	}
  
  delete data;
  return G_SOURCE_REMOVE; // Execute once
}

// Helper to push execution safely onto Flutter's UI Thread
static void run_on_main_thread(FlMethodChannel* channel, const std::string& method, FlValue* payload) {
  auto* data = new ThreadSafeDispatchData();
  data->channel = channel;
  data->method_name = method;
  data->payload = payload; // Transfers ownership

  // Targets Flutter's primary default loop configuration context 
  g_main_context_invoke(nullptr, dispatch_to_main_thread_cb, data);
}

static void client_callback(AvahiClient* client, AvahiClientState state, void* userdata);
static void resolve_callback(AvahiServiceResolver* r, AvahiIfIndex interface, AvahiProtocol protocol,
                             AvahiResolverEvent event, const char* name, const char* type,
                             const char* domain, const char* host_name, const AvahiAddress* address,
                             uint16_t port, AvahiStringList* txt, AvahiLookupResultFlags flags, void* userdata);
static void browser_callback(AvahiServiceBrowser* browser, AvahiIfIndex interface, AvahiProtocol protocol,
                             AvahiBrowserEvent event, const char* name, const char* type,
                             const char* domain, AvahiLookupResultFlags flags, void* userdata);

static void stop_discovery_internal(FlutterNsdPlugin* self) {
  if (self->browser) {
    avahi_service_browser_free(self->browser);
    self->browser = nullptr;
  }
  if (self->client) {
    avahi_client_free(self->client);
    self->client = nullptr;
  }
  if (self->poll) {
    avahi_glib_poll_free(self->poll);
    self->poll = nullptr;
  }
}

static void start_discovery_internal(FlutterNsdPlugin* self, const std::string& service_type) {
  if (self->browser != nullptr) {
    run_on_main_thread(self->channel, "onStartDiscoveryFailed", nullptr);
    return;
  }

  int error;
  self->poll = avahi_glib_poll_new(nullptr, G_PRIORITY_DEFAULT);
  self->client = avahi_client_new(avahi_glib_poll_get(self->poll), AVAHI_CLIENT_NO_FAIL, client_callback, self, &error);

  if (!self->client) {
    stop_discovery_internal(self);
    run_on_main_thread(self->channel, "onStartDiscoveryFailed", nullptr);
    return;
  }

  self->browser = avahi_service_browser_new(self->client, AVAHI_IF_UNSPEC, AVAHI_PROTO_UNSPEC,
                                            service_type.c_str(), nullptr, static_cast<AvahiLookupFlags>(0),
                                            browser_callback, self);

  if (!self->browser) {
    stop_discovery_internal(self);
    run_on_main_thread(self->channel, "onStartDiscoveryFailed", nullptr);
    return;
  }

  run_on_main_thread(self->channel, "onDiscoveryStarted", nullptr);
}

static void client_callback(AvahiClient* client, AvahiClientState state, void* userdata) {
  if (state == AVAHI_CLIENT_FAILURE) {
    g_warning("Avahi client failure: %s", avahi_strerror(avahi_client_errno(client)));
  }
}

// static void resolve_callback(AvahiServiceResolver* r, AvahiIfIndex interface, AvahiProtocol protocol,
//                              AvahiResolverEvent event, const char* name, const char* type,
//                              const char* domain, const char* host_name, const AvahiAddress* address,
//                              uint16_t port, AvahiStringList* txt, AvahiLookupResultFlags flags, void* userdata) {
//   FlutterNsdPlugin* self = FLUTTER_NSD_PLUGIN(userdata);

//   if (event == AVAHI_RESOLVER_FOUND) {
//     char addr[AVAHI_ADDRESS_STR_MAX];
//     avahi_address_snprint(addr, sizeof(addr), address);

// 	printf("### ADDRESS resolved: %s\n", addr);

//     FlValue* result = fl_value_new_map();
//     fl_value_set_string_take(result, "hostname", fl_value_new_string(host_name));
//     fl_value_set_string_take(result, "port", fl_value_new_int(static_cast<int64_t>(port)));
//     fl_value_set_string_take(result, "name", fl_value_new_string(name));

//     FlValue* host_addresses = fl_value_new_list();
//     fl_value_append_take(host_addresses, fl_value_new_string(addr));
//     fl_value_set_string_take(result, "hostAddresses", host_addresses);

//     FlValue* txt_records = fl_value_new_map(); 
//     fl_value_set_string_take(result, "txtRecords", txt_records);

//     // Securely dispatches data asynchronously into Flutter loop
//     run_on_main_thread(self->channel, "onServiceResolved", result);
//   }
//   avahi_service_resolver_free(r);
// }

static void resolve_callback(AvahiServiceResolver* r, AvahiIfIndex interface, AvahiProtocol protocol,
                             AvahiResolverEvent event, const char* name, const char* type,
                             const char* domain, const char* host_name, const AvahiAddress* address,
                             uint16_t port, AvahiStringList* txt, AvahiLookupResultFlags flags, void* userdata) {
  FlutterNsdPlugin* self = FLUTTER_NSD_PLUGIN(userdata);

  if (event == AVAHI_RESOLVER_FOUND) {
    char addr[AVAHI_ADDRESS_STR_MAX];
    avahi_address_snprint(addr, sizeof(addr), address);

    printf("[NSD Linux] RESOLVED: %s => %s\n", name, host_name);

    // Build the structural footprint required by flutter_nsd's NsdServiceInfo
    FlValue* result = fl_value_new_map();
    fl_value_set_string_take(result, "hostname", fl_value_new_string(host_name));
    fl_value_set_string_take(result, "port", fl_value_new_int(static_cast<int64_t>(port)));
    fl_value_set_string_take(result, "name", fl_value_new_string(name));

    FlValue* host_addresses = fl_value_new_list();
    fl_value_append_take(host_addresses, fl_value_new_string(addr));
    fl_value_set_string_take(result, "hostAddresses", host_addresses);

    // CRITICAL FIX: flutter_nsd expects text records to map specifically to Map<String, Uint8List>
    // An empty map works, but it MUST not contain plain strings if you parse actual TXT blocks later.
    FlValue* txt_records = fl_value_new_map(); 

    // Loop through the Avahi TXT records linked list
    for (AvahiStringList* i = txt; i; i = i->next) {
        char *key = NULL;
        char *value = NULL;
        size_t value_len = 0;

        // Safely parses "key=value" pairs out of the raw DNS-SD record configuration
        if (avahi_string_list_get_pair(i, &key, &value, &value_len) == 0) {
            if (key != NULL) {
                FlValue* val_bytes;
                if (value != NULL && value_len > 0) {
                    // Pack the raw byte string directly as an Uint8List footprint
                    val_bytes = fl_value_new_uint8_list((const uint8_t*)value, value_len);
                } else {
                    // If a key exists without an explicit value, pass an empty Uint8List
                    val_bytes = fl_value_new_uint8_list(NULL, 0);
                }
                
                fl_value_set_string_take(txt_records, key, val_bytes);
            }
            
            // Clean up the working memory allocations created by avahi_string_list_get_pair
            avahi_free(key);
            avahi_free(value);
        }
    }

    fl_value_set_string_take(result, "txt", txt_records);

    // Dispatch the payload safely to the UI thread
    run_on_main_thread(self->channel, "onServiceResolved", result);
  }
  avahi_service_resolver_free(r);
}


static void browser_callback(AvahiServiceBrowser* browser, AvahiIfIndex interface, AvahiProtocol protocol,
                             AvahiBrowserEvent event, const char* name, const char* type,
                             const char* domain, AvahiLookupResultFlags flags, void* userdata) {
  FlutterNsdPlugin* self = FLUTTER_NSD_PLUGIN(userdata);

  printf("[NSD Linux] BROWSER CALLBACK: %d, %s\n", event, name);

  switch (event) {
    case AVAHI_BROWSER_NEW:
      avahi_service_resolver_new(self->client, interface, protocol, name, type, domain,
                                  AVAHI_PROTO_UNSPEC, static_cast<AvahiLookupFlags>(0), resolve_callback, self);
      break;

    case AVAHI_BROWSER_REMOVE: {
      FlValue* result = fl_value_new_map();
      fl_value_set_string_take(result, "serviceName", fl_value_new_string(name));
      run_on_main_thread(self->channel, "onServiceLost", result);
      break;
    }
    default:
      break;
  }
}

static void flutter_nsd_plugin_handle_method_call(FlutterNsdPlugin* self, FlMethodCall* method_call) {
  g_autoptr(FlMethodResponse) response = nullptr;
  const gchar* method = fl_method_call_get_name(method_call);
  FlValue* args = fl_method_call_get_args(method_call);

  if (strcmp(method, "startDiscovery") == 0) {
    if (!args || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) {
      response = FL_METHOD_RESPONSE(fl_method_error_response_new("1001", "Missing arguments", nullptr));
      fl_method_call_respond(method_call, response, nullptr);
      return;
    }

    FlValue* service_type_val = fl_value_lookup_string(args, "serviceType");
    if (!service_type_val || fl_value_get_type(service_type_val) != FL_VALUE_TYPE_STRING) {
      response = FL_METHOD_RESPONSE(fl_method_error_response_new("1002", "Missing serviceType", nullptr));
      fl_method_call_respond(method_call, response, nullptr);
      return;
    }

    std::string service_type = fl_value_get_string(service_type_val);
    start_discovery_internal(self, service_type);

    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "stopDiscovery") == 0) {
    stop_discovery_internal(self);
    run_on_main_thread(self->channel, "onDiscoveryStopped", nullptr);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  fl_method_call_respond(method_call, response, nullptr);
}

static void flutter_nsd_plugin_dispose(GObject* object) {
  FlutterNsdPlugin* self = FLUTTER_NSD_PLUGIN(object);
  stop_discovery_internal(self);
  g_clear_object(&self->channel);
  G_OBJECT_CLASS(flutter_nsd_plugin_parent_class)->dispose(object);
}

static void flutter_nsd_plugin_class_init(FlutterNsdPluginClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = flutter_nsd_plugin_dispose;
}

static void flutter_nsd_plugin_init(FlutterNsdPlugin* self) {
  self->poll = nullptr;
  self->client = nullptr;
  self->browser = nullptr;
}

static void method_call_cb(FlMethodChannel* channel, FlMethodCall* method_call, gpointer user_data) {
  FlutterNsdPlugin* self = FLUTTER_NSD_PLUGIN(user_data);
  flutter_nsd_plugin_handle_method_call(self, method_call);
}

void flutter_nsd_plugin_register_with_registrar(FlPluginRegistrar* registrar) {
  // Use g_object_new to instantiate the GObject managed type safely
  FlutterNsdPlugin* plugin = FLUTTER_NSD_PLUGIN(g_object_new(flutter_nsd_plugin_get_type(), nullptr));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  plugin->channel = fl_method_channel_new(fl_plugin_registrar_get_messenger(registrar),
                                           "com.nimroddayan/flutter_nsd",
                                           FL_METHOD_CODEC(codec));

  // The final parameter uses g_object_unref to clean up the plugin lifecycle properly when Flutter unloads it
  fl_method_channel_set_method_call_handler(plugin->channel, method_call_cb, plugin, g_object_unref);
}
