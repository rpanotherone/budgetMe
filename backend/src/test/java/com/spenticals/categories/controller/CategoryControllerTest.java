package com.spenticals.categories.controller;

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

import com.spenticals.categories.dto.CategoryResponse;
import com.spenticals.categories.dto.CategoryTreeResponse;
import com.spenticals.categories.dto.CreateCategoryRequest;
import com.spenticals.categories.dto.UpdateCategoryRequest;
import com.spenticals.categories.service.CategoryService;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.ApiExceptionHandler;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.security.Principal;
import java.util.List;
import java.util.Map;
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
class CategoryControllerTest {

    @Mock
    private CategoryService service;

    private MockMvc mvc;
    private final Principal principal = () -> "user@example.com";
    private final UUID gid = UUID.randomUUID();
    private final UUID cid = UUID.randomUUID();
    private final String base = "/groups/" + gid + "/categories";

    @BeforeEach
    void setUp() {
        mvc = MockMvcBuilders.standaloneSetup(new CategoryController(service))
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

    private CategoryResponse response(boolean system) {
        return new CategoryResponse(cid, null, TransactionType.EXPENSE, "Groceries", system ? "Groceries" : null,
                "home", "#10B981", system, false, false, false, 10, 0, null);
    }

    @Test
    void listPassesFiltersAndReturnsTheTreeEnvelope() throws Exception {
        when(service.list(principal, gid, "EXPENSE", true, true)).thenReturn(new CategoryTreeResponse(
                Map.of("EXPENSE", 1, "INCOME", 0), List.of(response(true))));

        call(get(base).param("type", "EXPENSE").param("includeHidden", "true").param("includeArchived", "true"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.counts.EXPENSE").value(1))
                .andExpect(jsonPath("$.data.categories[0].name").value("Groceries"))
                .andExpect(jsonPath("$.data.categories[0].isSystem").value(true))
                .andExpect(jsonPath("$.data.categories[0].children").doesNotExist());
    }

    @Test
    void listDefaultsToHiddenAndArchivedOffAndBadFlagIs400() throws Exception {
        when(service.list(principal, gid, null, false, false))
                .thenReturn(new CategoryTreeResponse(Map.of(), List.of()));
        call(get(base)).andExpect(status().isOk());
        call(get(base).param("includeHidden", "maybe")).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Invalid request parameter"));
    }

    @Test
    void listWithABadTypeIs400FromTheService() throws Exception {
        when(service.list(principal, gid, "X", false, false)).thenThrow(new BadRequestException("type must be EXPENSE or INCOME"));
        call(get(base).param("type", "X")).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false)).andExpect(jsonPath("$.data").doesNotExist());
    }

    @Test
    void createReturns201WithTheCategory() throws Exception {
        when(service.create(eq(principal), eq(gid), any(CreateCategoryRequest.class))).thenReturn(response(false));
        json(post(base), "{\"name\":\"Pets\",\"type\":\"EXPENSE\",\"icon\":\"home\",\"color\":\"#FF0000\"}")
                .andExpect(status().isCreated()).andExpect(jsonPath("$.data.id").value(cid.toString()))
                .andExpect(jsonPath("$.data.isSystem").value(false));
        ArgumentCaptor<CreateCategoryRequest> req = ArgumentCaptor.forClass(CreateCategoryRequest.class);
        verify(service).create(eq(principal), eq(gid), req.capture());
        org.assertj.core.api.Assertions.assertThat(req.getValue().type()).isEqualTo(TransactionType.EXPENSE);
        org.assertj.core.api.Assertions.assertThat(req.getValue().name()).isEqualTo("Pets");
    }

    @Test
    void createValidatesTheBodyBeforeCallingTheService() throws Exception {
        for (String bad : new String[] {
                "{\"type\":\"EXPENSE\"}", // no name
                "{\"name\":\"  \",\"type\":\"EXPENSE\"}",
                "{\"name\":\"A\"}", // no type
                "{\"name\":\"A\",\"type\":\"SAVINGS\"}",
                "{\"name\":\"A\",\"type\":\"EXPENSE\",\"parentId\":\"not-a-uuid\"}",
                "{\"name\":\"A\\u0000B\",\"type\":\"EXPENSE\"}",
                "{\"name\":\"" + "é".repeat(201) + "\",\"type\":\"EXPENSE\"}", // more than 400 UTF-8 bytes
                "{\"name\":\"A\",\"type\":\"EXPENSE\",\"icon\":\"" + "x".repeat(65) + "\"}",
                "{\"name\":\"A\",\"type\":\"EXPENSE\",\"color\":\"" + "#".repeat(17) + "\"}",
                "not json", ""}) {
            json(post(base), bad).andExpect(status().isBadRequest()).andExpect(jsonPath("$.success").value(false));
        }
        verifyNoInteractions(service);
    }

    @Test
    void serviceErrorsKeepTheirStatusCodesAndTheEnvelope() throws Exception {
        when(service.create(eq(principal), eq(gid), any())).thenThrow(new ConflictException("A category named 'A' already exists here"));
        json(post(base), "{\"name\":\"A\",\"type\":\"EXPENSE\"}").andExpect(status().isConflict())
                .andExpect(jsonPath("$.success").value(false)).andExpect(jsonPath("$.message").value("A category named 'A' already exists here"));

        when(service.update(eq(principal), eq(gid), eq(cid), any())).thenThrow(new ResourceNotFoundException("Category not found"));
        json(patch(base + "/" + cid), "{\"name\":\"B\"}").andExpect(status().isNotFound())
                .andExpect(jsonPath("$.message").value("Category not found"));

        when(service.archive(principal, gid, cid)).thenThrow(new ForbiddenException("You do not have permission to do this in this group"));
        call(post(base + "/" + cid + "/archive")).andExpect(status().isForbidden());
    }

    @Test
    void patchPassesAllFields() throws Exception {
        UUID parent = UUID.randomUUID();
        when(service.update(eq(principal), eq(gid), eq(cid), any(UpdateCategoryRequest.class))).thenReturn(response(false));
        json(patch(base + "/" + cid), "{\"name\":\"N\",\"displayName\":\"D\",\"icon\":\"home\",\"color\":\"#000000\","
                + "\"parentId\":\"" + parent + "\",\"makeTopLevel\":false}").andExpect(status().isOk());
        ArgumentCaptor<UpdateCategoryRequest> req = ArgumentCaptor.forClass(UpdateCategoryRequest.class);
        verify(service).update(eq(principal), eq(gid), eq(cid), req.capture());
        UpdateCategoryRequest r = req.getValue();
        org.assertj.core.api.Assertions.assertThat(r.parentId()).isEqualTo(parent);
        org.assertj.core.api.Assertions.assertThat(r.makeTopLevel()).isFalse();
        org.assertj.core.api.Assertions.assertThat(r.displayName()).isEqualTo("D");
    }

    @Test
    void hideUnhideArchiveRestoreAndDeleteMapToTheService() throws Exception {
        when(service.setHidden(principal, gid, cid, true)).thenReturn(response(true));
        when(service.setHidden(principal, gid, cid, false)).thenReturn(response(true));
        when(service.archive(principal, gid, cid)).thenReturn(response(false));
        when(service.restore(principal, gid, cid)).thenReturn(response(false));

        call(post(base + "/" + cid + "/hide")).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("Category hidden"));
        call(post(base + "/" + cid + "/unhide")).andExpect(status().isOk());
        call(post(base + "/" + cid + "/archive")).andExpect(status().isOk());
        call(post(base + "/" + cid + "/restore")).andExpect(status().isOk());
        call(delete(base + "/" + cid)).andExpect(status().isOk()).andExpect(jsonPath("$.data").doesNotExist());
        verify(service).setHidden(principal, gid, cid, true);
        verify(service).setHidden(principal, gid, cid, false);
        verify(service).delete(principal, gid, cid);
    }

    @Test
    void deleteConflictIs409() throws Exception {
        doThrow(new ConflictException("This category is used by transactions, budgets or plans and cannot be deleted. Archive it instead"))
                .when(service).delete(principal, gid, cid);
        call(delete(base + "/" + cid)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value(org.hamcrest.Matchers.containsString("Archive it instead")));
    }

    @Test
    void malformedIdsInThePathAre400() throws Exception {
        call(get("/groups/not-a-uuid/categories")).andExpect(status().isBadRequest());
        call(post("/groups/" + gid + "/categories/xyz/hide")).andExpect(status().isBadRequest());
        call(delete("/groups/" + gid + "/categories/xyz")).andExpect(status().isBadRequest());
        verifyNoInteractions(service);
    }
}
