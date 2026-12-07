package com.spenticals.budgets.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.spenticals.budgets.dto.BudgetStatus;
import com.spenticals.budgets.dto.SummaryCategoryResponse;
import com.spenticals.budgets.dto.SummaryResponse;
import com.spenticals.budgets.service.BudgetSummaryService;
import com.spenticals.common.exception.ApiExceptionHandler;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.plans.dto.PlanResponse;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

@ExtendWith(MockitoExtension.class)
class SummaryControllerTest {

    @Mock
    private BudgetSummaryService service;

    private MockMvc mvc;
    private final Principal principal = () -> "user@example.com";
    private final UUID gid = UUID.randomUUID();
    private final UUID pid = UUID.randomUUID();
    private final String base = "/groups/" + gid + "/plans";

    @BeforeEach
    void setUp() {
        mvc = MockMvcBuilders.standaloneSetup(new SummaryController(service))
                .setControllerAdvice(new ApiExceptionHandler())
                .setMessageConverters(new MappingJackson2HttpMessageConverter(new ObjectMapper().findAndRegisterModules().disable(com.fasterxml.jackson.databind.SerializationFeature.WRITE_DATES_AS_TIMESTAMPS)))
                .build();
    }

    private ResultActions call(MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.principal(principal));
    }

    private SummaryResponse summary() {
        PlanResponse plan = new PlanResponse(pid, gid, "N", "INR", "MONTHLY", "2026-11", 2026, 11, LocalDate.of(2026, 11, 1),
                LocalDate.of(2026, 11, 30), new BigDecimal("1000.00"), new BigDecimal("400.00"), new BigDecimal("600.00"), 1,
                false, null, null);
        SummaryCategoryResponse row = new SummaryCategoryResponse(UUID.randomUUID(), UUID.randomUUID(), null, "Groceries",
                "shopping_cart", "#10B981", new BigDecimal("400.00"), new BigDecimal("320.00"), new BigDecimal("80.00"),
                new BigDecimal("80.00"), 80, BudgetStatus.NEARING);
        return new SummaryResponse(plan, new BigDecimal("1000.00"), new BigDecimal("400.00"), new BigDecimal("600.00"),
                new BigDecimal("320.00"), new BigDecimal("680.00"), new BigDecimal("32.00"), BudgetStatus.OK,
                BigDecimal.ZERO, List.of(row));
    }

    @Test
    void summaryReturnsTheEnvelopeWithAllFigures() throws Exception {
        when(service.summary(any(), eq(gid), eq(pid))).thenReturn(summary());
        call(get(base + "/" + pid + "/summary")).andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.message").value("Summary fetched"))
                .andExpect(jsonPath("$.data.totalAmount").value(1000.00))
                .andExpect(jsonPath("$.data.allocatedAmount").value(400.00))
                .andExpect(jsonPath("$.data.unallocatedAmount").value(600.00))
                .andExpect(jsonPath("$.data.spentAmount").value(320.00))
                .andExpect(jsonPath("$.data.remainingAmount").value(680.00))
                .andExpect(jsonPath("$.data.percentUsed").value(32.00))
                .andExpect(jsonPath("$.data.status").value("OK"))
                .andExpect(jsonPath("$.data.plan.period").value("2026-11"))
                .andExpect(jsonPath("$.data.categories[0].status").value("NEARING"))
                .andExpect(jsonPath("$.data.categories[0].categoryName").value("Groceries"))
                .andExpect(jsonPath("$.data.categories[0].percentUsed").value(80.00));
    }

    @Test
    void currentPassesTheMonthAndDefaultsToNone() throws Exception {
        when(service.current(any(), eq(gid), eq("2026-11"))).thenReturn(summary());
        when(service.current(any(), eq(gid), eq(null))).thenReturn(summary());
        call(get(base + "/current?month=2026-11")).andExpect(status().isOk());
        call(get(base + "/current")).andExpect(status().isOk()).andExpect(jsonPath("$.data.plan.id").value(pid.toString()));
    }

    @Test
    void currentIsRoutedBeforeThePlanIdPattern() throws Exception {
        // "current" is not parsed as a plan id (which would be a 400): it reaches the current-plan handler
        when(service.current(any(), eq(gid), eq(null))).thenThrow(new ResourceNotFoundException("No plan for this month"));
        call(get(base + "/current")).andExpect(status().isNotFound()).andExpect(jsonPath("$.message").value("No plan for this month"))
                .andExpect(jsonPath("$.success").value(false)).andExpect(jsonPath("$.data").doesNotExist());
    }

    @Test
    void errorsAndMalformedIds() throws Exception {
        when(service.current(any(), eq(gid), eq("bad"))).thenThrow(new BadRequestException("month must look like YYYY-MM"));
        call(get(base + "/current?month=bad")).andExpect(status().isBadRequest());
        call(get(base + "/not-a-uuid/summary")).andExpect(status().isBadRequest());
        call(get("/groups/not-a-uuid/plans/current")).andExpect(status().isBadRequest());
    }
}
