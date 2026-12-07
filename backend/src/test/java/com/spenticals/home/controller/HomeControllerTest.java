package com.spenticals.home.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.spenticals.budgets.dto.BudgetStatus;
import com.spenticals.common.exception.ApiExceptionHandler;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.home.dto.HomeAlert;
import com.spenticals.home.dto.HomeBudget;
import com.spenticals.home.dto.HomeDashboardResponse;
import com.spenticals.home.dto.HomeTopCategory;
import com.spenticals.home.dto.HomeTotals;
import com.spenticals.home.service.HomeDashboardService;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import java.math.BigDecimal;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

@ExtendWith(MockitoExtension.class)
class HomeControllerTest {

    @Mock
    private HomeDashboardService service;

    private MockMvc mvc;
    private final Principal principal = () -> "user@example.com";
    private final UUID gid = UUID.randomUUID();

    @BeforeEach
    void setUp() {
        mvc = MockMvcBuilders.standaloneSetup(new HomeController(service))
                .setControllerAdvice(new ApiExceptionHandler())
                .setMessageConverters(new MappingJackson2HttpMessageConverter(
                        new ObjectMapper().findAndRegisterModules().disable(SerializationFeature.WRITE_DATES_AS_TIMESTAMPS)))
                .build();
    }

    private HomeDashboardResponse response(HomeBudget budget) {
        UUID cat = UUID.randomUUID();
        return new HomeDashboardResponse("2026-11",
                new HomeTotals(new BigDecimal("200.00"), new BigDecimal("50.00"), new BigDecimal("150.00")), budget,
                List.of(new HomeTopCategory(cat, "Food", "icon", "#fff", new BigDecimal("50.00"), null, null, null, null)),
                List.of(),
                List.of(new HomeAlert(cat, "Food", "icon", "#fff", new BigDecimal("90.00"), new BigDecimal("100.00"),
                        new BigDecimal("90.00"), 80, BudgetStatus.NEARING)));
    }

    @Test
    void returnsTheEnvelopeWithEveryBlock() throws Exception {
        HomeBudget b = new HomeBudget(UUID.randomUUID(), "Nov", new BigDecimal("1000.00"), new BigDecimal("50.00"),
                new BigDecimal("950.00"), new BigDecimal("5.00"), BudgetStatus.OK);
        when(service.dashboard(any(), eq(gid), eq("2026-11"))).thenReturn(response(b));
        mvc.perform(get("/groups/" + gid + "/dashboard?month=2026-11").principal(principal))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.message").value("Dashboard fetched"))
                .andExpect(jsonPath("$.data.month").value("2026-11"))
                .andExpect(jsonPath("$.data.totals.income").value(200.00))
                .andExpect(jsonPath("$.data.totals.expense").value(50.00))
                .andExpect(jsonPath("$.data.totals.net").value(150.00))
                .andExpect(jsonPath("$.data.budget.totalAmount").value(1000.00))
                .andExpect(jsonPath("$.data.budget.status").value("OK"))
                .andExpect(jsonPath("$.data.topCategories[0].categoryName").value("Food"))
                .andExpect(jsonPath("$.data.topCategories[0].allocatedAmount").doesNotExist())
                .andExpect(jsonPath("$.data.recent").isEmpty())
                .andExpect(jsonPath("$.data.alerts[0].status").value("NEARING"));
    }

    @Test
    void monthDefaultsToNullAndNoPlanIsANullBudget() throws Exception {
        when(service.dashboard(any(), eq(gid), eq(null))).thenReturn(response(null));
        mvc.perform(get("/groups/" + gid + "/dashboard").principal(principal))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.budget").value((Object) null));
    }

    @Test
    void errorsUseTheEnvelope() throws Exception {
        when(service.dashboard(any(), eq(gid), eq("bad"))).thenThrow(new BadRequestException("month must look like YYYY-MM"));
        mvc.perform(get("/groups/" + gid + "/dashboard?month=bad").principal(principal)).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false));
        when(service.dashboard(any(), eq(gid), eq(null))).thenThrow(new ResourceNotFoundException("Group not found"));
        mvc.perform(get("/groups/" + gid + "/dashboard").principal(principal)).andExpect(status().isNotFound())
                .andExpect(jsonPath("$.message").value("Group not found"))
                .andExpect(jsonPath("$.data").doesNotExist());
        mvc.perform(get("/groups/not-a-uuid/dashboard").principal(principal)).andExpect(status().isBadRequest());
    }
}
