package com.spenticals.plans.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.spenticals.common.exception.ApiExceptionHandler;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.plans.dto.CreatePlanRequest;
import com.spenticals.plans.dto.PlanResponse;
import com.spenticals.plans.dto.UpdatePlanRequest;
import com.spenticals.plans.service.PlanService;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.LocalDate;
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
class PlanControllerTest {

    @Mock
    private PlanService service;

    private MockMvc mvc;
    private final Principal principal = () -> "user@example.com";
    private final UUID gid = UUID.randomUUID();
    private final UUID pid = UUID.randomUUID();
    private final String base = "/groups/" + gid + "/plans";

    @BeforeEach
    void setUp() {
        mvc = MockMvcBuilders.standaloneSetup(new PlanController(service))
                .setControllerAdvice(new ApiExceptionHandler())
                .setMessageConverters(new MappingJackson2HttpMessageConverter(new ObjectMapper().findAndRegisterModules().disable(com.fasterxml.jackson.databind.SerializationFeature.WRITE_DATES_AS_TIMESTAMPS)))
                .build();
    }

    private ResultActions json(MockHttpServletRequestBuilder request, String body) throws Exception {
        return mvc.perform(request.principal(principal).contentType(MediaType.APPLICATION_JSON).content(body));
    }

    private ResultActions call(MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.principal(principal));
    }

    private PlanResponse response() {
        return new PlanResponse(pid, gid, "November 2026 budget", "INR", "MONTHLY", "2026-11", 2026, 11,
                LocalDate.of(2026, 11, 1), LocalDate.of(2026, 11, 30), new BigDecimal("1000.00"),
                new BigDecimal("300.00"), new BigDecimal("700.00"), 2, false, null, null);
    }

    @Test
    void listPassesTheFiltersAndUsesTheEnvelope() throws Exception {
        when(service.list(any(), eq(gid), eq("2026-11"), eq(true))).thenReturn(List.of(response()));
        call(get(base + "?month=2026-11&includeArchived=true")).andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.message").value("Plans fetched"))
                .andExpect(jsonPath("$.data[0].period").value("2026-11"))
                .andExpect(jsonPath("$.data[0].totalAmount").value(1000.00))
                .andExpect(jsonPath("$.data[0].unallocatedAmount").value(700.00))
                .andExpect(jsonPath("$.data[0].copiedAllocations").doesNotExist());
    }

    @Test
    void listDefaultsToNoMonthAndNoArchived() throws Exception {
        when(service.list(any(), eq(gid), eq(null), eq(false))).thenReturn(List.of());
        call(get(base)).andExpect(status().isOk()).andExpect(jsonPath("$.data").isEmpty());
        call(get(base + "?includeArchived=maybe")).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Invalid request parameter"));
    }

    @Test
    void createReturns201AndPassesTheBody() throws Exception {
        when(service.create(any(), eq(gid), any(CreatePlanRequest.class))).thenReturn(response());
        json(post(base), "{\"year\":2026,\"month\":11,\"totalAmount\":1000.50,\"name\":\"X\",\"copyFromPrevious\":true}")
                .andExpect(status().isCreated()).andExpect(jsonPath("$.message").value("Plan created"))
                .andExpect(jsonPath("$.data.id").value(pid.toString()));
        ArgumentCaptor<CreatePlanRequest> c = ArgumentCaptor.forClass(CreatePlanRequest.class);
        verify(service).create(any(), eq(gid), c.capture());
        org.assertj.core.api.Assertions.assertThat(c.getValue().totalAmount()).isEqualByComparingTo("1000.50");
        org.assertj.core.api.Assertions.assertThat(c.getValue().copyFromPrevious()).isTrue();
        org.assertj.core.api.Assertions.assertThat(c.getValue().year()).isEqualTo(2026);
    }

    @Test
    void createValidationFailuresNeverReachTheService() throws Exception {
        json(post(base), "{\"month\":11}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false)).andExpect(jsonPath("$.data").doesNotExist());
        json(post(base), "{\"year\":2026}").andExpect(status().isBadRequest());
        json(post(base), "{\"year\":\"abc\",\"month\":1}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Malformed request body"));
        json(post(base), "{\"year\":2026,\"month\":1,\"name\":\"bad\\u0000\"}").andExpect(status().isBadRequest());
        json(post(base), "{\"year\":2026,\"month\":1,\"currency\":\"INRINRINR\"}").andExpect(status().isBadRequest());
        json(post(base), "{not json").andExpect(status().isBadRequest());
        verifyNoInteractions(service);
    }

    @Test
    void createBusinessErrorsMapToTheirStatuses() throws Exception {
        when(service.create(any(), eq(gid), any())).thenThrow(new ConflictException("month taken"));
        json(post(base), "{\"year\":2026,\"month\":11}").andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value("month taken"));
        doThrow(new BadRequestException("Only MONTHLY plans are supported")).when(service).create(any(), eq(gid), any());
        json(post(base), "{\"year\":2026,\"month\":11,\"periodType\":\"YEARLY\"}").andExpect(status().isBadRequest());
        doThrow(new ForbiddenException("no")).when(service).create(any(), eq(gid), any());
        json(post(base), "{\"year\":2026,\"month\":11}").andExpect(status().isForbidden());
        doThrow(new ResourceNotFoundException("Group not found")).when(service).create(any(), eq(gid), any());
        json(post(base), "{\"year\":2026,\"month\":11}").andExpect(status().isNotFound());
    }

    @Test
    void getPatchArchiveRestoreDelete() throws Exception {
        when(service.get(any(), eq(gid), eq(pid))).thenReturn(response());
        call(get(base + "/" + pid)).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Plan fetched"));

        when(service.update(any(), eq(gid), eq(pid), any(UpdatePlanRequest.class))).thenReturn(response());
        json(patch(base + "/" + pid), "{\"name\":\"N\",\"totalAmount\":5}").andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value("Plan updated"));
        json(patch(base + "/" + pid), "{\"name\":\"bad\\u0000\"}").andExpect(status().isBadRequest());

        when(service.archive(any(), eq(gid), eq(pid))).thenReturn(response());
        call(post(base + "/" + pid + "/archive")).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Plan archived"));
        when(service.restore(any(), eq(gid), eq(pid))).thenReturn(response());
        call(post(base + "/" + pid + "/restore")).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Plan restored"));

        call(delete(base + "/" + pid)).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Plan deleted"))
                .andExpect(jsonPath("$.data").doesNotExist());
        verify(service).delete(any(), eq(gid), eq(pid));
        doThrow(new ConflictException("has transactions")).when(service).delete(any(), eq(gid), eq(pid));
        call(delete(base + "/" + pid)).andExpect(status().isConflict());
    }

    @Test
    void malformedIdsAre400() throws Exception {
        call(get(base + "/not-a-uuid")).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Invalid request parameter"));
        call(get("/groups/not-a-uuid/plans")).andExpect(status().isBadRequest());
        call(delete(base + "/123")).andExpect(status().isBadRequest());
        verifyNoInteractions(service);
    }
}
