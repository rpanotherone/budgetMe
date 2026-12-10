package com.spenticals.transactions.controller;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.ApiExceptionHandler;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.transactions.dto.CreateTransactionRequest;
import com.spenticals.transactions.dto.CreatedByResponse;
import com.spenticals.transactions.dto.TransactionListQuery;
import com.spenticals.transactions.dto.TransactionPageResponse;
import com.spenticals.transactions.dto.TransactionResponse;
import com.spenticals.transactions.dto.TransactionSummaryResponse;
import com.spenticals.transactions.dto.TransactionTotals;
import com.spenticals.transactions.dto.UpdateTransactionRequest;
import com.spenticals.transactions.service.TransactionService;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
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
class TransactionControllerTest {

    @Mock
    private TransactionService service;

    private MockMvc mvc;
    private final Principal principal = () -> "user@example.com";
    private final UUID gid = UUID.randomUUID();
    private final UUID tid = UUID.randomUUID();
    private final UUID cid = UUID.randomUUID();
    private final String base = "/groups/" + gid + "/transactions";

    @BeforeEach
    void setUp() {
        mvc = MockMvcBuilders.standaloneSetup(new TransactionController(service,
                        org.mockito.Mockito.mock(com.spenticals.transactions.service.IdempotentTransactionService.class)))
                .setControllerAdvice(new ApiExceptionHandler())
                .setMessageConverters(new MappingJackson2HttpMessageConverter(
                        new ObjectMapper().findAndRegisterModules().disable(SerializationFeature.WRITE_DATES_AS_TIMESTAMPS)))
                .build();
    }

    private ResultActions json(MockHttpServletRequestBuilder request, String body) throws Exception {
        return mvc.perform(request.principal(principal).contentType(MediaType.APPLICATION_JSON).content(body));
    }

    private ResultActions call(MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.principal(principal));
    }

    private TransactionResponse response() {
        return new TransactionResponse(tid, gid, null, TransactionType.EXPENSE, new BigDecimal("250.50"),
                LocalDate.of(2026, 11, 10), "milk", cid, null, "Groceries", "shopping_cart", "#10B981",
                new CreatedByResponse(UUID.randomUUID(), "Asha"), true, 2, OffsetDateTime.now(), OffsetDateTime.now(),
                null, false, null);
    }

    private String createBody() {
        return "{\"type\":\"EXPENSE\",\"amount\":250.50,\"categoryId\":\"" + cid + "\",\"txnDate\":\"2026-11-10\",\"description\":\"milk\"}";
    }

    @Test
    void createReturns201WithTheEnvelopeAndPassesTheBody() throws Exception {
        when(service.create(any(), eq(gid), any(CreateTransactionRequest.class))).thenReturn(response());
        json(post(base), createBody()).andExpect(status().isCreated())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.message").value("Transaction created"))
                .andExpect(jsonPath("$.data.id").value(tid.toString()))
                .andExpect(jsonPath("$.data.amount").value(250.50))
                .andExpect(jsonPath("$.data.createdBy.name").value("Asha"))
                .andExpect(jsonPath("$.data.createdBy.email").doesNotExist())
                .andExpect(jsonPath("$.data.version").value(2))
                .andExpect(jsonPath("$.data.receiptUrl").doesNotExist());
        ArgumentCaptor<CreateTransactionRequest> c = ArgumentCaptor.forClass(CreateTransactionRequest.class);
        verify(service).create(any(), eq(gid), c.capture());
        assertThat(c.getValue().type()).isEqualTo("EXPENSE");
        assertThat(c.getValue().amount()).isEqualByComparingTo("250.50");
        assertThat(c.getValue().categoryId()).isEqualTo(cid);
        assertThat(c.getValue().txnDate()).isEqualTo(LocalDate.of(2026, 11, 10));
        assertThat(c.getValue().description()).isEqualTo("milk");
    }

    @Test
    void createIgnoresUnknownAndReservedFields() throws Exception {
        when(service.create(any(), eq(gid), any(CreateTransactionRequest.class))).thenReturn(response());
        json(post(base), "{\"type\":\"EXPENSE\",\"amount\":5,\"categoryId\":\"" + cid + "\",\"txnDate\":\"2026-11-10\","
                + "\"planId\":\"junk\",\"receiptUrl\":1,\"isRecurring\":\"x\",\"recurrenceRule\":[1],\"syncVersion\":\"a\"}")
                .andExpect(status().isCreated());
    }

    @Test
    void createAcceptsAMissingTxnDateAndPassesNullToTheService() throws Exception {
        when(service.create(any(), eq(gid), any(CreateTransactionRequest.class))).thenReturn(response());
        json(post(base), "{\"type\":\"EXPENSE\",\"amount\":5,\"categoryId\":\"" + cid + "\"}")
                .andExpect(status().isCreated());
        ArgumentCaptor<CreateTransactionRequest> c = ArgumentCaptor.forClass(CreateTransactionRequest.class);
        verify(service).create(any(), eq(gid), c.capture());
        assertThat(c.getValue().txnDate()).isNull();
    }

    @Test
    void createRejectsMissingAndMalformedFieldsBeforeTheService() throws Exception {
        for (String body : List.of("{}", "{\"type\":\"EXPENSE\"}",
                "{\"type\":\"\",\"amount\":5,\"categoryId\":\"" + cid + "\",\"txnDate\":\"2026-11-10\"}",
                "{\"type\":\"EXPENSE\",\"categoryId\":\"" + cid + "\",\"txnDate\":\"2026-11-10\"}",
                "{\"type\":\"EXPENSE\",\"amount\":5,\"txnDate\":\"2026-11-10\"}",
                "{\"type\":\"EXPENSE\",\"amount\":5,\"categoryId\":\"" + cid + "\",\"txnDate\":\"10-11-2026\"}",
                "{\"type\":\"EXPENSE\",\"amount\":\"abc\",\"categoryId\":\"" + cid + "\",\"txnDate\":\"2026-11-10\"}",
                "{\"type\":\"EXPENSE\",\"amount\":5,\"categoryId\":\"nope\",\"txnDate\":\"2026-11-10\"}",
                "{\"type\":\"EXPENSE\",\"amount\":5,\"categoryId\":\"" + cid + "\",\"txnDate\":\"2026-11-10\",\"description\":\"a\\nb\"}",
                "not json")) {
            json(post(base), body).andExpect(status().isBadRequest()).andExpect(jsonPath("$.success").value(false))
                    .andExpect(jsonPath("$.data").doesNotExist());
        }
        verifyNoInteractions(service);
    }

    @Test
    void serviceErrorsKeepTheirStatusAndMessage() throws Exception {
        when(service.create(any(), eq(gid), any())).thenThrow(new ForbiddenException("no"));
        json(post(base), createBody()).andExpect(status().isForbidden()).andExpect(jsonPath("$.message").value("no"));
        when(service.get(any(), eq(gid), eq(tid))).thenThrow(new ResourceNotFoundException("Transaction not found"));
        call(get(base + "/" + tid)).andExpect(status().isNotFound()).andExpect(jsonPath("$.message").value("Transaction not found"));
        when(service.update(any(), eq(gid), eq(tid), any())).thenThrow(new ConflictException("stale"));
        json(patch(base + "/" + tid), "{\"version\":1,\"amount\":5}").andExpect(status().isConflict());
    }

    @Test
    void getAndInvalidIds() throws Exception {
        when(service.get(any(), eq(gid), eq(tid))).thenReturn(response());
        call(get(base + "/" + tid)).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Transaction fetched"))
                .andExpect(jsonPath("$.data.categoryName").value("Groceries"));
        call(get(base + "/not-a-uuid")).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Invalid request parameter"));
    }

    @Test
    void patchNeedsAVersionAndPassesTheFields() throws Exception {
        when(service.update(any(), eq(gid), eq(tid), any(UpdateTransactionRequest.class))).thenReturn(response());
        json(patch(base + "/" + tid), "{\"amount\":5}").andExpect(status().isBadRequest());
        json(patch(base + "/" + tid), "{\"version\":\"abc\",\"amount\":5}").andExpect(status().isBadRequest());
        json(patch(base + "/" + tid), "{\"version\":1,\"description\":\"a\\u0000b\"}").andExpect(status().isBadRequest());
        json(patch(base + "/" + tid), "{\"version\":3,\"amount\":9.99,\"description\":\"x\",\"txnDate\":\"2026-11-11\",\"categoryId\":\"" + cid + "\",\"type\":\"EXPENSE\",\"planId\":\"junk\"}")
                .andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Transaction updated"));
        ArgumentCaptor<UpdateTransactionRequest> c = ArgumentCaptor.forClass(UpdateTransactionRequest.class);
        verify(service).update(any(), eq(gid), eq(tid), c.capture());
        assertThat(c.getValue().version()).isEqualTo(3L);
        assertThat(c.getValue().amount()).isEqualByComparingTo("9.99");
        assertThat(c.getValue().txnDate()).isEqualTo(LocalDate.of(2026, 11, 11));
        assertThat(c.getValue().categoryId()).isEqualTo(cid);
        assertThat(c.getValue().description()).isEqualTo("x");
    }

    @Test
    void deleteUsesTheEnvelopeWithNullData() throws Exception {
        call(delete(base + "/" + tid)).andExpect(status().isOk()).andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.message").value("Transaction deleted")).andExpect(jsonPath("$.data").doesNotExist());
        verify(service).delete(any(), eq(gid), eq(tid));
    }

    @Test
    void listPassesEveryFilterAndPagingParameter() throws Exception {
        TransactionPageResponse page = new TransactionPageResponse(List.of(response()), 1, 5, 11, 3, true,
                TransactionTotals.of(new BigDecimal("10"), new BigDecimal("4"), 11), List.of());
        when(service.list(any(), eq(gid), any(TransactionListQuery.class))).thenReturn(page);
        UUID creator = UUID.randomUUID();
        call(get(base + "?type=expense&categoryId=" + cid + "&from=2026-11-01&to=2026-11-30&q=milk&minAmount=1.5&maxAmount=99&createdBy="
                + creator + "&page=1&size=5")).andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value("Transactions fetched"))
                .andExpect(jsonPath("$.data.items[0].id").value(tid.toString()))
                .andExpect(jsonPath("$.data.totalCount").value(11))
                .andExpect(jsonPath("$.data.hasNext").value(true))
                .andExpect(jsonPath("$.data.totals.net").value(-6.00));
        ArgumentCaptor<TransactionListQuery> c = ArgumentCaptor.forClass(TransactionListQuery.class);
        verify(service).list(any(), eq(gid), c.capture());
        TransactionListQuery q = c.getValue();
        assertThat(q.type()).isEqualTo("expense");
        assertThat(q.categoryId()).isEqualTo(cid);
        assertThat(q.from()).isEqualTo(LocalDate.of(2026, 11, 1));
        assertThat(q.to()).isEqualTo(LocalDate.of(2026, 11, 30));
        assertThat(q.q()).isEqualTo("milk");
        assertThat(q.minAmount()).isEqualByComparingTo("1.5");
        assertThat(q.maxAmount()).isEqualByComparingTo("99");
        assertThat(q.createdBy()).isEqualTo(creator);
        assertThat(q.page()).isEqualTo(1);
        assertThat(q.size()).isEqualTo(5);
    }

    @Test
    void listWithoutParametersPassesNulls() throws Exception {
        when(service.list(any(), eq(gid), any(TransactionListQuery.class))).thenReturn(new TransactionPageResponse(List.of(), 0, 20, 0, 0,
                false, TransactionTotals.of(BigDecimal.ZERO, BigDecimal.ZERO, 0), List.of()));
        call(get(base)).andExpect(status().isOk()).andExpect(jsonPath("$.data.items").isEmpty());
        ArgumentCaptor<TransactionListQuery> c = ArgumentCaptor.forClass(TransactionListQuery.class);
        verify(service).list(any(), eq(gid), c.capture());
        assertThat(c.getValue()).isEqualTo(new TransactionListQuery(null, null, null, null, null, null, null, null, null, null));
    }

    @Test
    void malformedListParametersAre400() throws Exception {
        for (String bad : List.of("from=yesterday", "to=2026-13-01", "categoryId=x", "createdBy=x", "minAmount=abc", "page=abc", "size=1.5")) {
            call(get(base + "?" + bad)).andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.message").value("Invalid request parameter"));
        }
        verifyNoInteractions(service);
    }

    @Test
    void summaryNeedsBothDatesAndIsNotConfusedWithAnId() throws Exception {
        when(service.summary(any(), eq(gid), eq(LocalDate.of(2026, 11, 1)), eq(LocalDate.of(2026, 11, 30))))
                .thenReturn(new TransactionSummaryResponse(LocalDate.of(2026, 11, 1), LocalDate.of(2026, 11, 30),
                        TransactionTotals.of(new BigDecimal("5"), BigDecimal.ZERO, 1), List.of()));
        call(get(base + "/summary?from=2026-11-01&to=2026-11-30")).andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value("Transaction summary fetched"))
                .andExpect(jsonPath("$.data.totals.expense").value(5.00))
                .andExpect(jsonPath("$.data.from").value("2026-11-01"));
        call(get(base + "/summary?from=2026-11-01")).andExpect(status().isBadRequest());
        call(get(base + "/summary")).andExpect(status().isBadRequest());
        call(get(base + "/summary?from=a&to=b")).andExpect(status().isBadRequest());
        verify(service, org.mockito.Mockito.never()).get(any(), any(), any());
    }
}
