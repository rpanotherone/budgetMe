package com.spenticals.budgets.controller;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.spenticals.budgets.dto.AllocationListResponse;
import com.spenticals.budgets.dto.AllocationResponse;
import com.spenticals.budgets.dto.BulkAllocationsRequest;
import com.spenticals.budgets.dto.PatchThresholdRequest;
import com.spenticals.budgets.dto.PutAllocationRequest;
import com.spenticals.budgets.service.AllocationService;
import com.spenticals.common.exception.ApiExceptionHandler;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.MediaType;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

/** Standalone MockMvc: real controller, validation and ApiExceptionHandler; mocked service. */
@ExtendWith(MockitoExtension.class)
class AllocationControllerTest {

    @Mock
    private AllocationService service;

    private MockMvc mvc;
    private final Principal principal = () -> "user@example.com";
    private final UUID gid = UUID.randomUUID();
    private final UUID pid = UUID.randomUUID();
    private final UUID cid = UUID.randomUUID();
    private final String base = "/groups/" + gid + "/plans/" + pid + "/allocations";

    @BeforeEach
    void setUp() {
        mvc = MockMvcBuilders.standaloneSetup(new AllocationController(service))
                .setControllerAdvice(new ApiExceptionHandler())
                .setMessageConverters(new MappingJackson2HttpMessageConverter(new ObjectMapper()))
                .build();
    }

    private ResultActions json(MockHttpServletRequestBuilder request, String body) throws Exception {
        return mvc.perform(request.principal(principal).contentType(MediaType.APPLICATION_JSON).content(body));
    }

    private ResultActions call(MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.principal(principal));
    }

    private AllocationResponse allocation() {
        return new AllocationResponse(UUID.randomUUID(), pid, cid, null, "Groceries", "shopping_cart", "#10B981", false,
                false, new BigDecimal("250.50"), 90);
    }

    private AllocationListResponse list() {
        return new AllocationListResponse(pid, new BigDecimal("1000.00"), new BigDecimal("250.50"),
                new BigDecimal("749.50"), List.of(allocation()));
    }

    @Test
    void listUsesTheEnvelope() throws Exception {
        when(service.list(any(), eq(gid), eq(pid))).thenReturn(list());
        call(get(base)).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Allocations fetched"))
                .andExpect(jsonPath("$.data.unallocatedAmount").value(749.50))
                .andExpect(jsonPath("$.data.allocations[0].categoryName").value("Groceries"))
                .andExpect(jsonPath("$.data.allocations[0].alertThresholdPct").value(90));
    }

    @Test
    void putReturns201ForANewAllocationAnd200ForAnUpdate() throws Exception {
        when(service.put(any(), eq(gid), eq(pid), eq(cid), any(PutAllocationRequest.class)))
                .thenReturn(new AllocationService.AllocationWrite(allocation(), true))
                .thenReturn(new AllocationService.AllocationWrite(allocation(), false));
        json(put(base + "/" + cid), "{\"amount\":250.50,\"alertThresholdPct\":90}").andExpect(status().isCreated())
                .andExpect(jsonPath("$.message").value("Allocation created"));
        json(put(base + "/" + cid), "{\"amount\":300}").andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value("Allocation updated"));
        ArgumentCaptor<PutAllocationRequest> c = ArgumentCaptor.forClass(PutAllocationRequest.class);
        verify(service, org.mockito.Mockito.times(2)).put(any(), eq(gid), eq(pid), eq(cid), c.capture());
        assertThat(c.getAllValues().get(0).amount()).isEqualByComparingTo("250.50");
        assertThat(c.getAllValues().get(0).alertThresholdPct()).isEqualTo(90);
        assertThat(c.getAllValues().get(1).alertThresholdPct()).isNull();
    }

    @Test
    void putWithoutAnAmountOrWithGarbageIs400AndNeverReachesTheService() throws Exception {
        json(put(base + "/" + cid), "{}").andExpect(status().isBadRequest()).andExpect(jsonPath("$.success").value(false));
        json(put(base + "/" + cid), "{\"amount\":\"abc\"}").andExpect(status().isBadRequest());
        json(put(base + "/" + cid), "{\"amount\":5,\"alertThresholdPct\":\"high\"}").andExpect(status().isBadRequest());
        json(put(base + "/" + cid), "nope").andExpect(status().isBadRequest());
        json(put(base + "/not-a-uuid"), "{\"amount\":5}").andExpect(status().isBadRequest());
        verifyNoInteractions(service);
    }

    @Test
    void putErrorsMapToTheirStatuses() throws Exception {
        when(service.put(any(), eq(gid), eq(pid), eq(cid), any()))
                .thenThrow(new ConflictException("over total"))
                .thenThrow(new ForbiddenException("no"))
                .thenThrow(new ResourceNotFoundException("Plan not found"));
        json(put(base + "/" + cid), "{\"amount\":5}").andExpect(status().isConflict()).andExpect(jsonPath("$.message").value("over total"));
        json(put(base + "/" + cid), "{\"amount\":5}").andExpect(status().isForbidden());
        json(put(base + "/" + cid), "{\"amount\":5}").andExpect(status().isNotFound());
    }

    @Test
    void bulkReplacePassesTheListAndTotal() throws Exception {
        when(service.replaceAll(any(), eq(gid), eq(pid), any(BulkAllocationsRequest.class))).thenReturn(list());
        json(put(base), "{\"totalAmount\":2000,\"allocations\":[{\"categoryId\":\"" + cid + "\",\"amount\":10.5,\"alertThresholdPct\":75}]}")
                .andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Allocations saved"));
        ArgumentCaptor<BulkAllocationsRequest> c = ArgumentCaptor.forClass(BulkAllocationsRequest.class);
        verify(service).replaceAll(any(), eq(gid), eq(pid), c.capture());
        assertThat(c.getValue().totalAmount()).isEqualByComparingTo("2000");
        assertThat(c.getValue().allocations()).hasSize(1);
        assertThat(c.getValue().allocations().get(0).categoryId()).isEqualTo(cid);
        assertThat(c.getValue().allocations().get(0).amount()).isEqualByComparingTo("10.5");
    }

    @Test
    void bulkReplaceValidatesTheBody() throws Exception {
        json(put(base), "{}").andExpect(status().isBadRequest());
        json(put(base), "{\"allocations\":null}").andExpect(status().isBadRequest());
        json(put(base), "{\"allocations\":[null]}").andExpect(status().isBadRequest());
        json(put(base), "{\"allocations\":[{\"amount\":5}]}").andExpect(status().isBadRequest());
        json(put(base), "{\"allocations\":[{\"categoryId\":\"" + cid + "\"}]}").andExpect(status().isBadRequest());
        json(put(base), "{\"allocations\":[{\"categoryId\":\"x\",\"amount\":5}]}").andExpect(status().isBadRequest());
        StringBuilder big = new StringBuilder("{\"allocations\":[");
        for (int i = 0; i < 201; i++) {
            big.append(i == 0 ? "" : ",").append("{\"categoryId\":\"").append(UUID.randomUUID()).append("\",\"amount\":1}");
        }
        json(put(base), big.append("]}").toString()).andExpect(status().isBadRequest());
        verifyNoInteractions(service);
        when(service.replaceAll(any(), eq(gid), eq(pid), any())).thenReturn(
                new AllocationListResponse(pid, BigDecimal.ZERO, BigDecimal.ZERO, BigDecimal.ZERO, List.of()));
        json(put(base), "{\"allocations\":[]}").andExpect(status().isOk());
    }

    @Test
    void patchThresholdAndDelete() throws Exception {
        when(service.patchThreshold(any(), eq(gid), eq(pid), eq(cid), any(PatchThresholdRequest.class))).thenReturn(allocation());
        json(patch(base + "/" + cid), "{\"alertThresholdPct\":75}").andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value("Allocation updated"));
        json(patch(base + "/" + cid), "{}").andExpect(status().isBadRequest());
        json(patch(base + "/" + cid), "{\"alertThresholdPct\":\"x\"}").andExpect(status().isBadRequest());

        call(delete(base + "/" + cid)).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Allocation deleted"))
                .andExpect(jsonPath("$.data").doesNotExist());
        verify(service).delete(any(), eq(gid), eq(pid), eq(cid));
        call(delete(base + "/nope")).andExpect(status().isBadRequest());
    }
}
