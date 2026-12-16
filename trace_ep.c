#include <stdio.h>
#include <ucp/api/ucp.h>

#define CALL(fn, ...) do {                                              \
    printf("BEGIN %s\n", #fn);                                         \
    ucs_status_t status = fn(__VA_ARGS__);                              \
    printf("END %s %s\n", #fn, ucs_status_string(status));             \
    if (status != UCS_OK) return 1;                                     \
} while (0)

/* Isolate the API that triggers observation using one loopback endpoint. */
int main(void)
{
    ucp_context_h ctx;
    ucp_worker_h worker;
    ucp_ep_h ep;
    ucp_address_t *address;
    size_t length;
    ucp_params_t params = {.field_mask = UCP_PARAM_FIELD_FEATURES,
                           .features = UCP_FEATURE_TAG};
    ucp_worker_params_t wp = {0};
    ucp_ep_params_t peer = {.field_mask = UCP_EP_PARAM_FIELD_REMOTE_ADDRESS};
    CALL(ucp_init, &params, NULL, &ctx);
    CALL(ucp_worker_create, ctx, &wp, &worker);
    CALL(ucp_worker_get_address, worker, &address, &length);
    peer.address = address;
    CALL(ucp_ep_create, worker, &peer, &ep);
    ucp_worker_release_address(worker, address);
    ucp_ep_destroy(ep);
    ucp_worker_destroy(worker);
    ucp_cleanup(ctx);
    return 0;
}
