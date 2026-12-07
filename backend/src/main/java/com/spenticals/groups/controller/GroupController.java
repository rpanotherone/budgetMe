package com.spenticals.groups.controller;

import com.spenticals.common.web.ApiResponse;
import com.spenticals.groups.dto.ChangeMemberRoleRequest;
import com.spenticals.groups.dto.CreateGroupRequest;
import com.spenticals.groups.dto.GroupResponse;
import com.spenticals.groups.dto.GroupSummaryResponse;
import com.spenticals.groups.dto.InviteCodeResponse;
import com.spenticals.groups.dto.JoinGroupRequest;
import com.spenticals.groups.dto.JoinResult;
import com.spenticals.groups.dto.MemberResponse;
import com.spenticals.groups.dto.UpdateGroupRequest;
import com.spenticals.groups.service.GroupInviteService;
import com.spenticals.groups.service.GroupMemberService;
import com.spenticals.groups.service.GroupService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups")
public class GroupController {

    private final GroupService groupService;
    private final GroupMemberService memberService;
    private final GroupInviteService inviteService;

    public GroupController(GroupService groupService, GroupMemberService memberService,
            GroupInviteService inviteService) {
        this.groupService = groupService;
        this.memberService = memberService;
        this.inviteService = inviteService;
    }

    @PostMapping
    public ResponseEntity<ApiResponse<GroupResponse>> create(Principal principal,
            @Valid @RequestBody CreateGroupRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Group created", groupService.create(principal, request)));
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<GroupSummaryResponse>>> listMine(Principal principal) {
        return ResponseEntity.ok(ApiResponse.success("Groups fetched", groupService.listMine(principal)));
    }

    @GetMapping("/{groupId}")
    public ResponseEntity<ApiResponse<GroupResponse>> get(Principal principal, @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Group fetched", groupService.get(principal, groupId)));
    }

    @PatchMapping("/{groupId}")
    public ResponseEntity<ApiResponse<GroupResponse>> update(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody UpdateGroupRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Group updated", groupService.update(principal, groupId, request)));
    }

    @DeleteMapping("/{groupId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId) {
        groupService.delete(principal, groupId);
        return ResponseEntity.ok(ApiResponse.success("Group deleted", null));
    }

    /** 201 when the caller joined now, 200 when they were already a member (idempotent). */
    @PostMapping("/join")
    public ResponseEntity<ApiResponse<GroupResponse>> join(Principal principal,
            @Valid @RequestBody JoinGroupRequest request, HttpServletRequest http) {
        // getRemoteAddr only: forwarded headers count only if server.forward-headers-strategy is configured
        JoinResult result = inviteService.joinByCode(principal, request, http.getRemoteAddr());
        return ResponseEntity.status(result.created() ? HttpStatus.CREATED : HttpStatus.OK)
                .body(ApiResponse.success(result.created() ? "Joined group" : "Already a member of this group",
                        result.group()));
    }

    @PostMapping("/{groupId}/invite/rotate")
    public ResponseEntity<ApiResponse<InviteCodeResponse>> rotateInvite(Principal principal,
            @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Invite code rotated", inviteService.rotate(principal, groupId)));
    }

    @GetMapping("/{groupId}/members")
    public ResponseEntity<ApiResponse<List<MemberResponse>>> listMembers(Principal principal,
            @PathVariable UUID groupId) {
        return ResponseEntity.ok(ApiResponse.success("Members fetched", memberService.list(principal, groupId)));
    }

    @PatchMapping("/{groupId}/members/{userId}")
    public ResponseEntity<ApiResponse<MemberResponse>> changeRole(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID userId, @Valid @RequestBody ChangeMemberRoleRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Member role updated",
                memberService.changeRole(principal, groupId, userId, request)));
    }

    @DeleteMapping("/{groupId}/members/{userId}")
    public ResponseEntity<ApiResponse<Void>> removeMember(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID userId) {
        memberService.remove(principal, groupId, userId);
        return ResponseEntity.ok(ApiResponse.success("Member removed", null));
    }

    @PostMapping("/{groupId}/leave")
    public ResponseEntity<ApiResponse<Void>> leave(Principal principal, @PathVariable UUID groupId) {
        memberService.leave(principal, groupId);
        return ResponseEntity.ok(ApiResponse.success("You left the group", null));
    }
}
