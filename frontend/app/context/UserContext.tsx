import React, { createContext, useEffect, useState } from "react";
import { getUser, saveUser, clearUser, UserDetails } from "../storage/userStorage";

type UserContextType = {
  user: UserDetails | null;
  setUser: (u: UserDetails) => void;
  clear: () => void;
};

export const UserContext = createContext<UserContextType>({
  user: null,
  setUser: () => {},
  clear: () => {},
});

export const UserProvider = ({ children }: { children: React.ReactNode }) => {
  const [user, setUserState] = useState<UserDetails | null>(null);

  useEffect(() => {
    (async () => {
      const savedUser = await getUser();
      if (savedUser) setUserState(savedUser);
    })();
  }, []);

  const setUser = (u: UserDetails) => {
    setUserState(u);
    saveUser(u);
  };

  const clear = () => {
    setUserState(null);
    clearUser();
  };

  return (
    <UserContext.Provider value={{ user, setUser, clear }}>
      {children}
    </UserContext.Provider>
  );
};
