package com.spenticals.groups.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.ApiExceptionHandler;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.common.exception.TooManyRequestsException;
import com.spenticals.groups.dto.GroupResponse;
import com.spenticals.groups.dto.GroupSummaryResponse;
import com.spenticals.groups.dto.InviteCodeResponse;
import com.spenticals.groups.dto.JoinResult;
import com.spenticals.groups.dto.MemberResponse;
import com.spenticals.groups.service.GroupInviteService;
import com.spenticals.groups.service.GroupMemberService;
import com.spenticals.groups.service.GroupService;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import java.security.Principal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.MediaType;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

/** Standalone MockMvc: real controller, validation and ApiExceptionHandler; mocked services. Status codes and error bodies. */
@ExtendWith(MockitoExtension.class)
class GroupControllerTest {

    @Mock
    private GroupService groupService;
    @Mock
    private GroupMemberService memberService;
    @Mock
    private GroupInviteService inviteService;

    private MockMvc mvc;
    private final Principal principal = () -> "user@example.com";
    private final UUID gid = UUID.randomUUID();
    private final UUID uid = UUID.randomUUID();

    @BeforeEach
    void setUp() {
        ObjectMapper om = new ObjectMapper().registerModule(new JavaTimeModule());
        mvc = MockMvcBuilders.standaloneSetup(new GroupController(groupService, memberService, inviteService))
                .setControllerAdvice(new ApiExceptionHandler())
                .setMessageConverters(new MappingJackson2HttpMessageConverter(om))
                .build();
    }

    private ResultActions json(MockHttpServletRequestBuilder request, String body) throws Exception {
        return mvc.perform(request.principal(principal).contentType(MediaType.APPLICATION_JSON).content(body));
    }

    private ResultActions call(MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.principal(principal));
    }

    private GroupResponse response(String code) {
        return new GroupResponse(gid, "Home", GroupType.FAMILY, MemberRole.ADMIN, 1, uid, code, null);
    }

    // ---- create -------------------------------------------------------------------------------------------------

    @Test
    void createReturns201WithTheGroup() throws Exception {
        when(groupService.create(any(), any())).thenReturn(response("ABCDEFGHJKMN"));
        json(post("/groups"), "{\"name\":\"Home\",\"type\":\"FAMILY\"}")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.id").value(gid.toString()))
                .andExpect(jsonPath("$.data.inviteCode").value("ABCDEFGHJKMN"))
                .andExpect(jsonPath("$.data.myRole").value("ADMIN"));
    }

    @Test
    void createValidationErrorsAre400WithTheUsualBody() throws Exception {
        json(post("/groups"), "{\"name\":\"\",\"type\":\"FAMILY\"}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false)).andExpect(jsonPath("$.message").value(org.hamcrest.Matchers.startsWith("name ")));
        json(post("/groups"), "{\"name\":\"Home\"}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value(org.hamcrest.Matchers.startsWith("type ")));
        json(post("/groups"), "{\"name\":\"Home\",\"type\":\"CLUB\"}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Malformed request body"));
        json(post("/groups"), "{\"name\":\"bad\\u0000name\",\"type\":\"FAMILY\"}").andExpect(status().isBadRequest());
        json(post("/groups"), "{oops").andExpect(status().isBadRequest());
        verifyNoInteractions(groupService);
    }

    @Test
    void serviceErrorsMapToTheirStatusCodes() throws Exception {
        when(groupService.create(any(), any())).thenThrow(new BadRequestException("A personal group is created automatically"));
        json(post("/groups"), "{\"name\":\"Home\",\"type\":\"PERSONAL\"}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("A personal group is created automatically"))
                .andExpect(jsonPath("$.data").doesNotExist());
    }

    // ---- read ---------------------------------------------------------------------------------------------------

    @Test
    void listReturns200() throws Exception {
        when(groupService.listMine(any())).thenReturn(List.of(
                new GroupSummaryResponse(gid, "Personal", GroupType.PERSONAL, MemberRole.ADMIN, 1, uid)));
        call(get("/groups")).andExpect(status().isOk()).andExpect(jsonPath("$.data[0].type").value("PERSONAL"))
                .andExpect(jsonPath("$.data[0].memberCount").value(1)).andExpect(jsonPath("$.data[0].inviteCode").doesNotExist());
    }

    @Test
    void getUnknownOrForeignGroupIs404AndBadIdIs400() throws Exception {
        when(groupService.get(any(), eq(gid))).thenThrow(new ResourceNotFoundException("Group not found"));
        call(get("/groups/" + gid)).andExpect(status().isNotFound()).andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.message").value("Group not found"));
        call(get("/groups/not-a-uuid")).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Invalid request parameter"));
    }

    // ---- update / delete ----------------------------------------------------------------------------------------

    @Test
    void updateIs200ButForbiddenForNonAdminsAndValidated() throws Exception {
        when(groupService.update(any(), eq(gid), any())).thenReturn(response(null));
        json(patch("/groups/" + gid), "{\"name\":\"New\"}").andExpect(status().isOk())
                .andExpect(jsonPath("$.data.inviteCode").doesNotExist()); // null codes are not serialised at all

        when(groupService.update(any(), eq(gid), any())).thenThrow(new ForbiddenException("You do not have permission"));
        json(patch("/groups/" + gid), "{\"name\":\"New\"}").andExpect(status().isForbidden())
                .andExpect(jsonPath("$.success").value(false)).andExpect(jsonPath("$.message").value("You do not have permission"));

        json(patch("/groups/" + gid), "{\"name\":\"bad\\nname\"}").andExpect(status().isBadRequest());
    }

    @Test
    void deleteIs200AndPersonalIs409() throws Exception {
        call(delete("/groups/" + gid)).andExpect(status().isOk()).andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data").doesNotExist());
        doThrow(new ConflictException("A personal group cannot be deleted")).when(groupService).delete(any(), eq(gid));
        call(delete("/groups/" + gid)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value("A personal group cannot be deleted"));
    }

    // ---- join / invite ------------------------------------------------------------------------------------------

    @Test
    void joinIs201WhenNewAnd200WhenAlreadyAMember() throws Exception {
        when(inviteService.joinByCode(any(), any(), anyString())).thenReturn(new JoinResult(response(null), true));
        json(post("/groups/join"), "{\"inviteCode\":\"ABCDEFGHJKMN\"}").andExpect(status().isCreated())
                .andExpect(jsonPath("$.message").value("Joined group"));
        when(inviteService.joinByCode(any(), any(), anyString())).thenReturn(new JoinResult(response(null), false));
        json(post("/groups/join"), "{\"inviteCode\":\"ABCDEFGHJKMN\"}").andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value("Already a member of this group"));
    }

    @Test
    void joinPassesTheClientAddressAndMapsErrors() throws Exception {
        when(inviteService.joinByCode(any(), any(), eq("10.1.2.3"))).thenThrow(new ResourceNotFoundException("Invite code is invalid"));
        mvc.perform(post("/groups/join").principal(principal).with(r -> {
            r.setRemoteAddr("10.1.2.3");
            return r;
        }).contentType(MediaType.APPLICATION_JSON).content("{\"inviteCode\":\"ABCDEFGHJKMN\"}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.message").value("Invite code is invalid"));
        verify(inviteService).joinByCode(any(), any(), eq("10.1.2.3"));
    }

    @Test
    void joinRateLimitIs429WithRetryAfter() throws Exception {
        when(inviteService.joinByCode(any(), any(), anyString())).thenThrow(new TooManyRequestsException("Too many attempts", 42));
        json(post("/groups/join"), "{\"inviteCode\":\"ABCDEFGHJKMN\"}").andExpect(status().isTooManyRequests())
                .andExpect(header().string("Retry-After", "42")).andExpect(jsonPath("$.success").value(false));
    }

    @Test
    void joinValidation() throws Exception {
        json(post("/groups/join"), "{\"inviteCode\":\"\"}").andExpect(status().isBadRequest());
        json(post("/groups/join"), "{}").andExpect(status().isBadRequest());
        json(post("/groups/join"), "{\"inviteCode\":\"" + "A".repeat(65) + "\"}").andExpect(status().isBadRequest());
        verify(inviteService, never()).joinByCode(any(), any(), anyString());
    }

    @Test
    void rotateReturnsTheNewCode() throws Exception {
        when(inviteService.rotate(any(), eq(gid))).thenReturn(new InviteCodeResponse("NEWCODE23456", OffsetDateTime.now()));
        call(post("/groups/" + gid + "/invite/rotate")).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.inviteCode").value("NEWCODE23456")).andExpect(jsonPath("$.data.rotatedAt").exists());
    }

    // ---- members ------------------------------------------------------------------------------------------------

    @Test
    void membersEndpoints() throws Exception {
        when(memberService.list(any(), eq(gid))).thenReturn(List.of(
                new MemberResponse(uid, "Asha", MemberRole.ADMIN, OffsetDateTime.now(), null)));
        call(get("/groups/" + gid + "/members")).andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].displayName").value("Asha")).andExpect(jsonPath("$.data[0].email").doesNotExist());

        when(memberService.changeRole(any(), eq(gid), eq(uid), any()))
                .thenReturn(new MemberResponse(uid, "Asha", MemberRole.EDITOR, OffsetDateTime.now(), "a@example.com"));
        json(patch("/groups/" + gid + "/members/" + uid), "{\"role\":\"EDITOR\"}").andExpect(status().isOk())
                .andExpect(jsonPath("$.data.role").value("EDITOR")).andExpect(jsonPath("$.data.email").value("a@example.com"));
        json(patch("/groups/" + gid + "/members/" + uid), "{\"role\":\"\"}").andExpect(status().isBadRequest());
        json(patch("/groups/" + gid + "/members/" + uid), "{}").andExpect(status().isBadRequest());
        json(patch("/groups/" + gid + "/members/not-a-uuid"), "{\"role\":\"EDITOR\"}").andExpect(status().isBadRequest());
    }

    @Test
    void lastAdminGuardIs409WithAClearMessage() throws Exception {
        String message = "A group must keep at least one admin. Make another member an admin first, or delete the group.";
        when(memberService.changeRole(any(), eq(gid), eq(uid), any())).thenThrow(new ConflictException(message));
        doThrow(new ConflictException(message)).when(memberService).remove(any(), eq(gid), eq(uid));
        doThrow(new ConflictException(message)).when(memberService).leave(any(), eq(gid));

        json(patch("/groups/" + gid + "/members/" + uid), "{\"role\":\"VIEWER\"}").andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value(message));
        call(delete("/groups/" + gid + "/members/" + uid)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value(message));
        call(post("/groups/" + gid + "/leave")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value(message));
    }

    @Test
    void removeAndLeaveSucceedWith200() throws Exception {
        call(delete("/groups/" + gid + "/members/" + uid)).andExpect(status().isOk()).andExpect(jsonPath("$.success").value(true));
        call(post("/groups/" + gid + "/leave")).andExpect(status().isOk()).andExpect(jsonPath("$.message").value("You left the group"));
        verify(memberService).remove(any(), eq(gid), eq(uid));
        verify(memberService).leave(any(), eq(gid));
    }

    @Test
    void unknownMemberIs404() throws Exception {
        doThrow(new ResourceNotFoundException("Member not found")).when(memberService).remove(any(), eq(gid), eq(uid));
        call(delete("/groups/" + gid + "/members/" + uid)).andExpect(status().isNotFound())
                .andExpect(jsonPath("$.message").value("Member not found"));
    }

    @Test
    void unsupportedMethodIs405() throws Exception {
        call(put405("/groups/" + gid)).andExpect(status().isMethodNotAllowed());
    }

    private static MockHttpServletRequestBuilder put405(String path) {
        return org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(path);
    }
}
