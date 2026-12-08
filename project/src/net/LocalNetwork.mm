#import "IOSToolsInternal.h"

#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>

static bool iostools_local_is_lan(const char *name)
{
	return strncmp(name, "en", 2) == 0 || strncmp(name, "bridge", 6) == 0;
}

char *iostools_local_address(void)
{
	struct ifaddrs *list = NULL;
	if (getifaddrs(&list) != 0)
		return iostools_copy(@"");
	NSString *found = @"";
	NSString *fallback = @"";
	for (struct ifaddrs *item = list; item != NULL; item = item->ifa_next)
	{
		if (item->ifa_addr == NULL || item->ifa_addr->sa_family != AF_INET || (item->ifa_flags & IFF_UP) == 0 || (item->ifa_flags & IFF_LOOPBACK) != 0)
			continue;
		char buffer[INET_ADDRSTRLEN];
		struct sockaddr_in *address = (struct sockaddr_in *)item->ifa_addr;
		if (inet_ntop(AF_INET, &address->sin_addr, buffer, sizeof(buffer)) == NULL)
			continue;
		if (strcmp(item->ifa_name, "en0") == 0)
		{
			found = [NSString stringWithUTF8String:buffer];
			break;
		}
		if (iostools_local_is_lan(item->ifa_name) && fallback.length == 0)
			fallback = [NSString stringWithUTF8String:buffer];
	}
	freeifaddrs(list);
	return iostools_copy(found.length > 0 ? found : fallback);
}

char *iostools_local_broadcast(void)
{
	struct ifaddrs *list = NULL;
	if (getifaddrs(&list) != 0)
		return iostools_copy(@"255.255.255.255");
	NSString *found = @"255.255.255.255";
	for (struct ifaddrs *item = list; item != NULL; item = item->ifa_next)
	{
		if (item->ifa_addr == NULL || item->ifa_addr->sa_family != AF_INET || item->ifa_netmask == NULL || (item->ifa_flags & IFF_UP) == 0 || !iostools_local_is_lan(item->ifa_name))
			continue;
		struct sockaddr_in *address = (struct sockaddr_in *)item->ifa_addr;
		struct sockaddr_in *mask = (struct sockaddr_in *)item->ifa_netmask;
		struct in_addr broadcast;
		broadcast.s_addr = address->sin_addr.s_addr | ~mask->sin_addr.s_addr;
		char buffer[INET_ADDRSTRLEN];
		if (inet_ntop(AF_INET, &broadcast, buffer, sizeof(buffer)) != NULL)
		{
			found = [NSString stringWithUTF8String:buffer];
			if (strcmp(item->ifa_name, "en0") == 0)
				break;
		}
	}
	freeifaddrs(list);
	return iostools_copy(found);
}

char *iostools_local_addresses(void)
{
	NSMutableArray *result = [NSMutableArray array];
	struct ifaddrs *list = NULL;
	if (getifaddrs(&list) == 0)
	{
		for (struct ifaddrs *item = list; item != NULL; item = item->ifa_next)
		{
			if (item->ifa_addr == NULL || (item->ifa_flags & IFF_UP) == 0 || (item->ifa_flags & IFF_LOOPBACK) != 0)
				continue;
			int family = item->ifa_addr->sa_family;
			if (family != AF_INET && family != AF_INET6)
				continue;
			char buffer[INET6_ADDRSTRLEN];
			const void *raw = family == AF_INET ? (const void *)&((struct sockaddr_in *)item->ifa_addr)->sin_addr : (const void *)&((struct sockaddr_in6 *)item->ifa_addr)->sin6_addr;
			if (inet_ntop(family, raw, buffer, sizeof(buffer)) == NULL)
				continue;
			NSString *name = [NSString stringWithUTF8String:item->ifa_name];
			BOOL linkLocal = family == AF_INET6 && IN6_IS_ADDR_LINKLOCAL(&((struct sockaddr_in6 *)item->ifa_addr)->sin6_addr);
			[result addObject:@{
				@"address": [NSString stringWithUTF8String:buffer],
				@"iface": name,
				@"ipv6": @(family == AF_INET6),
				@"linkLocal": @(linkLocal),
				@"wifi": @([name isEqualToString:@"en0"]),
				@"hotspot": @([name hasPrefix:@"bridge"]),
				@"cellular": @([name hasPrefix:@"pdp_ip"])
			}];
		}
		freeifaddrs(list);
	}
	NSData *data = [NSJSONSerialization dataWithJSONObject:result options:0 error:nil];
	return iostools_copy(data != nil ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"[]");
}

bool iostools_local_network_request(int port)
{
	char *addressText = iostools_local_address();
	NSString *local = addressText != NULL ? [NSString stringWithUTF8String:addressText] : @"";
	free(addressText);
	if (local.length == 0)
		return false;

	int sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
	if (sock < 0)
		return false;

	NSArray<NSString *> *parts = [local componentsSeparatedByString:@"."];
	NSMutableArray<NSString *> *targets = [NSMutableArray array];
	if (parts.count == 4)
	{
		[targets addObject:[NSString stringWithFormat:@"%@.%@.%@.1", parts[0], parts[1], parts[2]]];
		[targets addObject:[NSString stringWithFormat:@"%@.%@.%@.255", parts[0], parts[1], parts[2]]];
	}

	const char payload[] = "iostools-local-network";
	bool sent = false;
	for (NSString *target in targets)
	{
		struct sockaddr_in destination;
		memset(&destination, 0, sizeof(destination));
		destination.sin_family = AF_INET;
		destination.sin_port = htons((uint16_t)(port > 0 && port < 65536 ? port : 9));
		if (inet_pton(AF_INET, target.UTF8String, &destination.sin_addr) != 1)
			continue;
		if (sendto(sock, payload, sizeof(payload) - 1, 0, (struct sockaddr *)&destination, sizeof(destination)) >= 0)
			sent = true;
	}
	close(sock);
	return sent;
}

bool iostools_local_has_usage_description(void)
{
	return [[NSBundle mainBundle] objectForInfoDictionaryKey:@"NSLocalNetworkUsageDescription"] != nil;
}
