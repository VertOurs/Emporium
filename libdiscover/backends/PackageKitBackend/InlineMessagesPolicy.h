/*
 *   SPDX-FileCopyrightText: 2026 VertOurs
 *
 *   SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
 */

#pragma once

#include <QString>
#include <array>
#include <cstddef>
#include <cstdint>

/**
 * The part of InlineMessages.h that knows no message of Discover, so that a
 * unit test can run it (InlineMessagesTest.cpp): the messages the PackageKit
 * backend has to say, each under its name, and the one that shows.
 */
namespace InlineMessagesPolicy
{
/// The messages, the most important first: the first one that has something to say shows
enum class Name : std::uint8_t {
    /// Repositories are being enabled, then the lists refreshed: the answer to a click
    Working,
    /// The system no longer gets updates
    EndOfLife,
    /// Repositories on for urpmi and off for dnf
    UrpmiAlignment,
    /// A new version of Mageia
    NewVersion,
};
constexpr std::size_t names = 4;

/**
 * @p Message is a pointer, null for "nothing". A message has an identity (what
 * one reads of it): the same message again is not a change, and the one that
 * is there stays, with its button.
 */
template<typename Message>
class Table
{
public:
    /// @returns whether what shows has changed
    bool show(Name name, const QString &identity, const Message &message)
    {
        Slot &slot = m_slots[index(name)];
        if (slot.used && slot.identity == identity) {
            return false;
        }
        slot = {.used = true, .identity = identity, .message = message};
        return first() == index(name);
    }

    /// Takes this message away, and only it. @returns whether what shows has changed
    bool withdraw(Name name)
    {
        const std::size_t shown = first();
        m_slots[index(name)] = {};
        return shown == index(name);
    }

    /// The message that shows, null when there is nothing to say
    Message top() const
    {
        const std::size_t shown = first();
        return shown < names ? m_slots[shown].message : Message();
    }

private:
    struct Slot {
        bool used = false;
        QString identity;
        Message message;
    };

    static constexpr std::size_t index(Name name)
    {
        return static_cast<std::size_t>(name);
    }

    std::size_t first() const
    {
        std::size_t i = 0;
        while (i < names && !m_slots[i].used) {
            ++i;
        }
        return i;
    }

    std::array<Slot, names> m_slots;
};
}
