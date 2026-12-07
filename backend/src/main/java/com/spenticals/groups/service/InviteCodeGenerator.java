package com.spenticals.groups.service;

import com.spenticals.groups.repository.GroupRepository;
import java.security.SecureRandom;
import org.springframework.stereotype.Component;

/**
 * Invite codes: {@value #LENGTH} characters from a 31-character alphabet without look-alikes (no 0/O, 1/I/L), drawn
 * with {@link SecureRandom} (about 59 bits), so a code cannot be guessed or predicted. Fits {@code varchar(20)}.
 */
@Component
public class InviteCodeGenerator {

    public static final int LENGTH = 12;
    static final String ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
    private static final int MAX_ATTEMPTS = 8;

    private final SecureRandom random = new SecureRandom();
    private final GroupRepository groupRepository;

    public InviteCodeGenerator(GroupRepository groupRepository) {
        this.groupRepository = groupRepository;
    }

    public String generate() {
        StringBuilder sb = new StringBuilder(LENGTH);
        for (int i = 0; i < LENGTH; i++) {
            sb.append(ALPHABET.charAt(random.nextInt(ALPHABET.length())));
        }
        return sb.toString();
    }

    /** A code that no group (active or archived) currently holds; the unique index still has the last word. */
    public String generateUnused() {
        for (int i = 0; i < MAX_ATTEMPTS; i++) {
            String code = generate();
            if (!groupRepository.existsByInviteCode(code)) {
                return code;
            }
        }
        throw new IllegalStateException("Could not generate an unused invite code");
    }
}
