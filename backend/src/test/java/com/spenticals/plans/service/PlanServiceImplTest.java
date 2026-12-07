package com.spenticals.plans.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.budgets.entity.BudgetAllocation;
import com.spenticals.budgets.repository.BudgetAllocationRepository;
import com.spenticals.budgets.service.AllocationService;
import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.PeriodType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.plans.dto.CreatePlanRequest;
import com.spenticals.plans.dto.PlanResponse;
import com.spenticals.plans.dto.UpdatePlanRequest;
import com.spenticals.plans.entity.Plan;
import com.spenticals.plans.mapper.PlanMapper;
import com.spenticals.plans.repository.PlanAllocationTotals;
import com.spenticals.plans.repository.PlanRepository;
import com.spenticals.plans.validator.PlanValidator;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.dao.DataIntegrityViolationException;

/** Every rule of the plan service with mocked repositories (no database). */
@ExtendWith(MockitoExtension.class)
class PlanServiceImplTest {

    @Mock
    private CurrentUserService currentUserService;
    @Mock
    private GroupAccessService accessService;
    @Mock
    private PlanRepository planRepository;
    @Mock
    private BudgetAllocationRepository allocationRepository;
    @Mock
    private AllocationService allocationService;

    private PlanServiceImpl service;
    private final Principal principal = () -> "user@example.com";
    private User user;
    private Group group;
    private GroupAccess access;

    @BeforeEach
    void setUp() {
        service = new PlanServiceImpl(currentUserService, accessService, planRepository, allocationRepository,
                allocationService, new PlanValidator(), new PlanMapper());
        user = new User();
        user.setId(UUID.randomUUID());
        group = new Group();
        group.setId(UUID.randomUUID());
        group.setType(GroupType.FAMILY);
        access = new GroupAccess(group, null, user);
        lenient().when(currentUserService.requireActiveUser(principal)).thenReturn(user);
        lenient().when(accessService.requireRoleForUpdate(eq(group.getId()), eq(user), any(MemberRole.class))).thenReturn(access);
        lenient().when(accessService.requireMember(eq(group.getId()), any(Principal.class))).thenReturn(access);
        lenient().when(planRepository.saveAndFlush(any(Plan.class))).thenAnswer(i -> {
            Plan p = i.getArgument(0);
            if (p.getId() == null) {
                p.setId(UUID.randomUUID());
            }
            return p;
        });
        lenient().when(allocationRepository.findAllOfPlan(any(UUID.class))).thenReturn(List.of());
    }

    private Plan plan(int year, int month, String total) {
        Plan p = new Plan();
        p.setId(UUID.randomUUID());
        p.setGroup(group);
        p.setName("Plan " + month);
        p.setCurrency("INR");
        p.setPeriodType(PeriodType.MONTHLY);
        p.setStartDate(LocalDate.of(year, month, 1));
        p.setEndDate(LocalDate.of(year, month, 1).plusMonths(1).minusDays(1));
        p.setTotalAmount(new BigDecimal(total));
        lenient().when(planRepository.findInGroup(group.getId(), p.getId())).thenReturn(Optional.of(p));
        return p;
    }

    private CreatePlanRequest create(int year, int month, String total, Boolean copy) {
        return new CreatePlanRequest(year, month, total == null ? null : new BigDecimal(total), null, null, null, copy);
    }

    // ---- create -------------------------------------------------------------------------------------------------------

    @Test
    void createBuildsAMonthlyInrPlanWithComputedDatesDefaultNameAndZeroTotal() {
        PlanResponse r = service.create(principal, group.getId(), create(2026, 11, null, null));
        ArgumentCaptor<Plan> saved = ArgumentCaptor.forClass(Plan.class);
        verify(planRepository).saveAndFlush(saved.capture());
        Plan p = saved.getValue();
        assertThat(p.getStartDate()).isEqualTo(LocalDate.of(2026, 11, 1));
        assertThat(p.getEndDate()).isEqualTo(LocalDate.of(2026, 11, 30));
        assertThat(p.getName()).isEqualTo("November 2026 budget");
        assertThat(p.getCurrency()).isEqualTo("INR");
        assertThat(p.getPeriodType()).isEqualTo(PeriodType.MONTHLY);
        assertThat(p.getTotalAmount()).isEqualByComparingTo("0");
        assertThat(p.getGroup()).isSameAs(group);
        assertThat(r.period()).isEqualTo("2026-11");
        assertThat(r.unallocatedAmount()).isEqualByComparingTo("0");
        assertThat(r.copiedAllocations()).isNull();
    }

    @Test
    void createKeepsTheGivenNameAndTotalAndFebruaryLeapEnd() {
        service.create(principal, group.getId(),
                new CreatePlanRequest(2028, 2, new BigDecimal("1234.5"), "  My plan ", "inr", "monthly", false));
        ArgumentCaptor<Plan> saved = ArgumentCaptor.forClass(Plan.class);
        verify(planRepository).saveAndFlush(saved.capture());
        assertThat(saved.getValue().getName()).isEqualTo("My plan");
        assertThat(saved.getValue().getTotalAmount()).isEqualByComparingTo("1234.50");
        assertThat(saved.getValue().getEndDate()).isEqualTo(LocalDate.of(2028, 2, 29));
        verify(allocationService, never()).copyAllocations(any(), any(), any());
    }

    @Test
    void createRejectsInvalidInputBeforeWritingAnything() {
        List<CreatePlanRequest> bad = List.of(
                new CreatePlanRequest(2019, 12, null, null, null, null, null),
                new CreatePlanRequest(2026, 13, null, null, null, null, null),
                new CreatePlanRequest(2026, 1, null, null, "USD", null, null),
                new CreatePlanRequest(2026, 1, null, null, null, "YEARLY", null),
                new CreatePlanRequest(2026, 1, new BigDecimal("-1"), null, null, null, null),
                new CreatePlanRequest(2026, 1, new BigDecimal("1.234"), null, null, null, null),
                new CreatePlanRequest(2026, 1, null, "x".repeat(101), null, null, null));
        for (CreatePlanRequest r : bad) {
            assertThatThrownBy(() -> service.create(principal, group.getId(), r)).isInstanceOf(BadRequestException.class);
        }
        verify(planRepository, never()).saveAndFlush(any(Plan.class));
    }

    @Test
    void createIsA409WhenTheMonthHasAnActivePlanAndAlsoWhenTheDatabaseSaysSo() {
        Plan existingNov = plan(2026, 11, "0");
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 11, 1))).thenReturn(Optional.of(existingNov));
        assertThatThrownBy(() -> service.create(principal, group.getId(), create(2026, 11, null, null)))
                .isInstanceOf(ConflictException.class).hasMessage(PlanServiceImpl.MONTH_TAKEN_MESSAGE);
        verify(planRepository, never()).saveAndFlush(any(Plan.class));

        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 12, 1))).thenReturn(Optional.empty());
        doThrow(new DataIntegrityViolationException("uq_plans_group_month_active")).when(planRepository).saveAndFlush(any(Plan.class));
        assertThatThrownBy(() -> service.create(principal, group.getId(), create(2026, 12, null, null)))
                .isInstanceOf(ConflictException.class).hasMessage(PlanServiceImpl.MONTH_TAKEN_MESSAGE);
    }

    @Test
    void copyFromPreviousUsesThePreviousTotalAndCopiesAllocations() {
        Plan october = plan(2026, 10, "5000.00");
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 11, 1))).thenReturn(Optional.empty());
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 10, 1))).thenReturn(Optional.of(october));
        when(allocationService.copyAllocations(eq(access), eq(october), any(Plan.class)))
                .thenReturn(new AllocationService.CopyResult(3, 1));
        PlanResponse r = service.create(principal, group.getId(), create(2026, 11, null, true));
        ArgumentCaptor<Plan> saved = ArgumentCaptor.forClass(Plan.class);
        verify(planRepository).saveAndFlush(saved.capture());
        assertThat(saved.getValue().getTotalAmount()).isEqualByComparingTo("5000");
        assertThat(r.copiedAllocations()).isEqualTo(3);
        assertThat(r.skippedAllocations()).isEqualTo(1);
    }

    @Test
    void copyFromPreviousAcceptsAnExplicitTotalAndCrossesTheYearBoundary() {
        Plan december = plan(2026, 12, "900.00");
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2027, 1, 1))).thenReturn(Optional.empty());
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 12, 1))).thenReturn(Optional.of(december));
        when(allocationService.copyAllocations(any(), any(), any())).thenReturn(new AllocationService.CopyResult(0, 0));
        service.create(principal, group.getId(), create(2027, 1, "1200", true));
        ArgumentCaptor<Plan> saved = ArgumentCaptor.forClass(Plan.class);
        verify(planRepository).saveAndFlush(saved.capture());
        assertThat(saved.getValue().getTotalAmount()).isEqualByComparingTo("1200");
        assertThat(saved.getValue().getStartDate()).isEqualTo(LocalDate.of(2027, 1, 1));
    }

    @Test
    void copyFromPreviousWithoutAPreviousPlanIs404AndCreatesNothing() {
        when(planRepository.findActiveByMonth(any(), any())).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.create(principal, group.getId(), create(2026, 11, null, true)))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage(PlanServiceImpl.NO_PREVIOUS_MESSAGE);
        verify(planRepository, never()).saveAndFlush(any(Plan.class));
    }

    @Test
    void writesNeedEditorAndReadsNeedMembership() {
        when(accessService.requireRoleForUpdate(eq(group.getId()), eq(user), eq(MemberRole.EDITOR)))
                .thenThrow(new ForbiddenException("no"));
        UUID id = UUID.randomUUID();
        assertThatThrownBy(() -> service.create(principal, group.getId(), create(2026, 1, null, null))).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.update(principal, group.getId(), id, new UpdatePlanRequest("x", null))).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.archive(principal, group.getId(), id)).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.restore(principal, group.getId(), id)).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), id)).isInstanceOf(ForbiddenException.class);
        verify(planRepository, never()).saveAndFlush(any(Plan.class));
        verify(planRepository, never()).delete(any(Plan.class));

        when(accessService.requireMember(eq(group.getId()), any(Principal.class))).thenThrow(new ResourceNotFoundException("Group not found"));
        assertThatThrownBy(() -> service.get(principal, group.getId(), id)).hasMessage("Group not found");
        assertThatThrownBy(() -> service.list(principal, group.getId(), null, false)).hasMessage("Group not found");
    }

    // ---- read ---------------------------------------------------------------------------------------------------------

    @Test
    void getUnknownPlanIs404() {
        assertThatThrownBy(() -> service.get(principal, group.getId(), UUID.randomUUID()))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage(PlanServiceImpl.NOT_FOUND_MESSAGE);
    }

    @Test
    void getReturnsAllocationTotals() {
        Plan p = plan(2026, 11, "1000.00");
        BudgetAllocation a = new BudgetAllocation();
        a.setAllocatedAmount(new BigDecimal("250.25"));
        when(allocationRepository.findAllOfPlan(p.getId())).thenReturn(List.of(a));
        PlanResponse r = service.get(principal, group.getId(), p.getId());
        assertThat(r.allocationCount()).isEqualTo(1);
        assertThat(r.allocatedAmount()).isEqualByComparingTo("250.25");
        assertThat(r.unallocatedAmount()).isEqualByComparingTo("749.75");
    }

    @Test
    void listUsesOneTotalsQueryAndTheMonthFilter() {
        Plan nov = plan(2026, 11, "1000.00");
        Plan oct = plan(2026, 10, "500.00");
        when(planRepository.allocationTotals(group.getId())).thenReturn(List.of(new PlanAllocationTotals(nov.getId(), 2, new BigDecimal("300"))));
        when(planRepository.list(eq(group.getId()), any(LocalDate.class), any(LocalDate.class), eq(false))).thenReturn(List.of(nov, oct));
        List<PlanResponse> r = service.list(principal, group.getId(), null, false);
        assertThat(r).extracting(PlanResponse::period).containsExactly("2026-11", "2026-10");
        assertThat(r.get(0).allocatedAmount()).isEqualByComparingTo("300");
        assertThat(r.get(0).allocationCount()).isEqualTo(2);
        assertThat(r.get(1).allocatedAmount()).isEqualByComparingTo("0");
        assertThat(r.get(1).unallocatedAmount()).isEqualByComparingTo("500");
        verify(allocationRepository, never()).findAllOfPlan(any());

        when(planRepository.list(group.getId(), LocalDate.of(2026, 10, 1), LocalDate.of(2026, 10, 1), true)).thenReturn(List.of(oct));
        assertThat(service.list(principal, group.getId(), "2026-10", true)).hasSize(1);
        assertThatThrownBy(() -> service.list(principal, group.getId(), "2026-1", false)).isInstanceOf(BadRequestException.class);
    }

    // ---- update -------------------------------------------------------------------------------------------------------

    @Test
    void updateChangesNameAndTotalAndNeedsAtLeastOneField() {
        Plan p = plan(2026, 11, "1000.00");
        when(planRepository.sumAllocations(p.getId())).thenReturn(new BigDecimal("400.00"));
        PlanResponse r = service.update(principal, group.getId(), p.getId(), new UpdatePlanRequest(" New ", new BigDecimal("2000")));
        assertThat(p.getName()).isEqualTo("New");
        assertThat(p.getTotalAmount()).isEqualByComparingTo("2000");
        assertThat(r.totalAmount()).isEqualByComparingTo("2000");
        assertThatThrownBy(() -> service.update(principal, group.getId(), p.getId(), new UpdatePlanRequest(null, null)))
                .isInstanceOf(BadRequestException.class).hasMessage(PlanServiceImpl.NOTHING_TO_UPDATE_MESSAGE);
        assertThatThrownBy(() -> service.update(principal, group.getId(), p.getId(), new UpdatePlanRequest(" ", null)))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.update(principal, group.getId(), p.getId(), new UpdatePlanRequest(null, new BigDecimal("-1"))))
                .isInstanceOf(BadRequestException.class);
    }

    @Test
    void updateCannotLowerTheTotalBelowWhatIsAllocatedButExactlyEqualIsFine() {
        Plan p = plan(2026, 11, "1000.00");
        when(planRepository.sumAllocations(p.getId())).thenReturn(new BigDecimal("600.00"));
        assertThatThrownBy(() -> service.update(principal, group.getId(), p.getId(), new UpdatePlanRequest(null, new BigDecimal("599.99"))))
                .isInstanceOf(ConflictException.class).hasMessageContaining("less than what is already allocated");
        assertThat(p.getTotalAmount()).isEqualByComparingTo("1000");
        service.update(principal, group.getId(), p.getId(), new UpdatePlanRequest(null, new BigDecimal("600")));
        assertThat(p.getTotalAmount()).isEqualByComparingTo("600");
    }

    @Test
    void updateOfAnArchivedOrUnknownPlanIsRefused() {
        Plan p = plan(2026, 11, "1000.00");
        p.setArchivedAt(java.time.OffsetDateTime.now());
        assertThatThrownBy(() -> service.update(principal, group.getId(), p.getId(), new UpdatePlanRequest("x", null)))
                .isInstanceOf(ConflictException.class).hasMessage(PlanServiceImpl.ARCHIVED_EDIT_MESSAGE);
        assertThatThrownBy(() -> service.update(principal, group.getId(), UUID.randomUUID(), new UpdatePlanRequest("x", null)))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    // ---- archive / restore / delete -------------------------------------------------------------------------------------

    @Test
    void archiveAndRestoreAreIdempotent() {
        Plan p = plan(2026, 11, "1000.00");
        service.archive(principal, group.getId(), p.getId());
        assertThat(p.isArchived()).isTrue();
        var stamp = p.getArchivedAt();
        service.archive(principal, group.getId(), p.getId());
        assertThat(p.getArchivedAt()).isEqualTo(stamp);
        when(planRepository.findActiveByMonth(group.getId(), p.getStartDate())).thenReturn(Optional.empty());
        service.restore(principal, group.getId(), p.getId());
        assertThat(p.isArchived()).isFalse();
        service.restore(principal, group.getId(), p.getId());
        assertThat(p.isArchived()).isFalse();
    }

    @Test
    void restoreIsA409WhenTheMonthIsTakenAgain() {
        Plan p = plan(2026, 11, "1000.00");
        p.setArchivedAt(java.time.OffsetDateTime.now());
        Plan taker = plan(2026, 11, "5");
        when(planRepository.findActiveByMonth(group.getId(), p.getStartDate())).thenReturn(Optional.of(taker));
        assertThatThrownBy(() -> service.restore(principal, group.getId(), p.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(PlanServiceImpl.MONTH_TAKEN_MESSAGE);
        assertThat(p.isArchived()).isTrue();
        verify(planRepository, never()).saveAndFlush(p);
    }

    @Test
    void deleteRemovesAllocationsAndPlanButNotWhenTransactionsExist() {
        Plan p = plan(2026, 11, "1000.00");
        when(planRepository.hasTransactions(p.getId())).thenReturn(true);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), p.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(PlanServiceImpl.HAS_TRANSACTIONS_MESSAGE);
        verify(planRepository, never()).delete(any(Plan.class));
        verify(allocationRepository, never()).deleteAllOfPlan(any());

        when(planRepository.hasTransactions(p.getId())).thenReturn(false);
        service.delete(principal, group.getId(), p.getId());
        verify(allocationRepository).deleteAllOfPlan(p.getId());
        verify(planRepository).delete(p);
    }

    @Test
    void deleteOfAPlanReferencedElsewhereIs409AndUnknownIs404() {
        Plan p = plan(2026, 11, "1000.00");
        doThrow(new DataIntegrityViolationException("fk")).when(planRepository).delete(p);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), p.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(PlanServiceImpl.IN_USE_MESSAGE);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), UUID.randomUUID()))
                .isInstanceOf(ResourceNotFoundException.class);
    }
}
